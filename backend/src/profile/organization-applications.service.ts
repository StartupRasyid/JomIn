import {
  BadRequestException, ConflictException, ForbiddenException, Injectable,
  InternalServerErrorException, NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { isEmail, isURL } from 'class-validator';
import { randomUUID } from 'crypto';
import { PrismaService } from '../prisma/prisma.service.js';
import { OrganizationApplicationDto } from './dto/organization-application.dto.js';
import 'multer';

@Injectable()
export class OrganizationApplicationsService {
  private readonly storage: SupabaseClient;
  private readonly bucket = 'organization-evidence';

  constructor(private readonly prisma: PrismaService, config: ConfigService) {
    this.storage = createClient(config.getOrThrow<string>('SUPABASE_URL'),
      config.getOrThrow<string>('SUPABASE_SERVICE_ROLE_KEY'));
  }

  async mine(userId: string) {
    const application = await this.prisma.organization_applications.findUnique({ where: { user_id: userId } });
    if (!application) return null;
    const { proof_path, ...details } = application;
    return { ...details, hasFile: !!proof_path };
  }

  private fileType(file: Express.Multer.File): { ext: string; mime: string } {
    const b = file.buffer;
    if (b.length >= 3 && b.subarray(0, 3).equals(Buffer.from([0xff, 0xd8, 0xff]))) return { ext: 'jpg', mime: 'image/jpeg' };
    if (b.length >= 8 && b.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) return { ext: 'png', mime: 'image/png' };
    if (b.length >= 12 && b.toString('ascii', 0, 4) === 'RIFF' && b.toString('ascii', 8, 12) === 'WEBP') return { ext: 'webp', mime: 'image/webp' };
    if (b.length >= 5 && b.toString('ascii', 0, 5) === '%PDF-') return { ext: 'pdf', mime: 'application/pdf' };
    throw new BadRequestException('Proof must be a JPG, PNG, WebP or PDF file.');
  }

  private async upload(userId: string, file: Express.Multer.File) {
    const type = this.fileType(file);
    const bucket = await this.storage.storage.getBucket(this.bucket);
    if (bucket.error) {
      const created = await this.storage.storage.createBucket(this.bucket, {
        public: false, fileSizeLimit: 5 * 1024 * 1024,
        allowedMimeTypes: ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'],
      });
      if (created.error) throw new InternalServerErrorException('Evidence storage is unavailable.');
    } else if (bucket.data.public) {
      throw new InternalServerErrorException('Evidence storage must be private.');
    }
    const path = userId + '/' + randomUUID() + '.' + type.ext;
    const result = await this.storage.storage.from(this.bucket).upload(path, file.buffer, { contentType: type.mime });
    if (result.error) throw new InternalServerErrorException('Could not upload proof.');
    return path;
  }

  async submit(userId: string, dto: OrganizationApplicationDto, file?: Express.Multer.File) {
    const user = await this.prisma.users.findUnique({ where: { user_id: userId },
      select: { role: true, is_banned: true, is_verified: true } });
    if (!user || user.role !== 'student' || user.is_banned || !user.is_verified)
      throw new ForbiddenException('A verified student account is required.');
    const existing = await this.prisma.organization_applications.findUnique({ where: { user_id: userId } });
    if (existing && !['changes_requested', 'information_requested', 'rejected'].includes(existing.status))
      throw new ConflictException('Your application is already under review.');
    const name = dto.organiserName.trim();
    const affiliation = dto.affiliation.trim();
    const representativeRole = dto.representativeRole.trim();
    const description = dto.description.trim();
    const email = dto.contactEmail.trim();
    const url = dto.proofUrl?.trim() || null;
    if (name.length < 2 || affiliation.length < 2 || representativeRole.length < 2 || description.length < 20 || !isEmail(email) ||
        dto.declaration !== 'true')
      throw new BadRequestException('Complete all required details and confirm your declaration.');
    if (url && !isURL(url, { protocols: ['https', 'http'], require_protocol: true }))
      throw new BadRequestException('Provide a valid HTTP or HTTPS proof link.');
    if (!url && !file && !existing?.proof_path)
      throw new BadRequestException('Provide a proof file or link.');
    const newPath = file ? await this.upload(userId, file) : null;
    const path = newPath ?? existing?.proof_path ?? null;
    const data = { organiser_name: name, organisation_type: dto.organisationType,
      description, affiliation, representative_role: representativeRole, contact_email: email, proof_url: url, proof_path: path,
      status: 'pending', review_reason: null, submitted_at: new Date() };
    try {
      await this.prisma.$transaction(async (tx) => {
        if (existing) {
          const changed = await tx.organization_applications.updateMany({
            where: { user_id: userId, status: { in: ['changes_requested', 'information_requested', 'rejected'] } }, data });
          if (!changed.count) throw new ConflictException('Your application is already under review.');
        } else {
          await tx.organization_applications.create({ data: { user_id: userId, ...data } });
        }
        await tx.users.update({ where: { user_id: userId }, data: {
          organization_review_status: 'pending', organization_review_reason: null } });
      });
    } catch (error) {
      if (newPath) await this.storage.storage.from(this.bucket).remove([newPath]);
      throw error;
    }
    if (newPath && existing?.proof_path)
      await this.storage.storage.from(this.bucket).remove([existing.proof_path]);
    return this.mine(userId);
  }

  async proofUrl(userId: string) {
    const application = await this.prisma.organization_applications.findUnique({ where: { user_id: userId } });
    if (!application?.proof_path) throw new NotFoundException('No uploaded proof found.');
    const result = await this.storage.storage.from(this.bucket).createSignedUrl(application.proof_path, 300);
    if (result.error) throw new InternalServerErrorException('Could not open proof.');
    return { url: result.data.signedUrl };
  }
}
