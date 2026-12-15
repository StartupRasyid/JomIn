import {
  BadRequestException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { randomUUID } from 'crypto';
import { PrismaService } from '../prisma/prisma.service.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';
import 'multer';

const AVATAR_TYPES: Record<string, string> = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
};

@Injectable()
export class ProfileService {
  private readonly supabase: SupabaseClient;
  private readonly bucket = 'event-media';

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {
    this.supabase = createClient(
      this.config.getOrThrow<string>('SUPABASE_URL'),
      this.config.getOrThrow<string>('SUPABASE_SERVICE_ROLE_KEY'),
    );
  }

  async getMyProfile(userId: string) {
    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: {
        user_id: true,
        full_name: true,
        faculty: true,
        year_of_study: true,
        role: true,
        avatar_url: true,
        student_profiles: { select: { bio: true } },
        events: {
          orderBy: { created_at: 'desc' },
          select: {
            event_id: true,
            title: true,
            media_url: true,
            media_type: true,
          },
        },
      },
    });

    if (!user) {
      throw new NotFoundException('User not found');
    }

    return {
      userId: user.user_id,
      fullName: user.full_name,
      faculty: user.faculty,
      yearOfStudy: user.year_of_study,
      role: user.role,
      avatarUrl: user.avatar_url,
      bio: user.student_profiles?.bio ?? null,
      postCount: user.events.length,
      followersCount: 0,
      followingCount: 0,
      posts: user.events.map((e) => ({
        eventId: e.event_id,
        title: e.title,
        mediaUrl: e.media_url,
        mediaType: e.media_type,
      })),
    };
  }

  async updateMyProfile(userId: string, dto: UpdateProfileDto) {
    const exists = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: { user_id: true },
    });
    if (!exists) {
      throw new NotFoundException('User not found');
    }

    const fullName = dto.fullName?.trim();
    if (dto.fullName !== undefined && !fullName) {
      throw new BadRequestException('Name cannot be empty.');
    }

    await this.prisma.$transaction(async (tx) => {
      if (fullName) {
        await tx.users.update({
          where: { user_id: userId },
          data: { full_name: fullName, updated_at: new Date() },
        });
      }

      if (dto.bio !== undefined) {
        const bio = dto.bio.trim() || null;
        await tx.student_profiles.upsert({
          where: { user_id: userId },
          create: { user_id: userId, bio },
          update: { bio },
        });
      }
    });

    return this.getMyProfile(userId);
  }

  async uploadAvatar(userId: string, file: Express.Multer.File) {
    if (!file) {
      throw new BadRequestException('No image file provided.');
    }
    const ext = AVATAR_TYPES[file.mimetype];
    if (!ext) {
      throw new BadRequestException('Avatar must be a JPG, PNG or WebP image.');
    }

    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: { avatar_url: true },
    });
    if (!user) {
      throw new NotFoundException('User not found');
    }

    const filePath = `avatars/${userId}/${randomUUID()}${ext}`;
    const { error } = await this.supabase.storage
      .from(this.bucket)
      .upload(filePath, file.buffer, {
        contentType: file.mimetype,
        upsert: false,
      });
    if (error) {
      throw new InternalServerErrorException(`Upload failed: ${error.message}`);
    }

    const { data } = this.supabase.storage
      .from(this.bucket)
      .getPublicUrl(filePath);

    await this.prisma.users.update({
      where: { user_id: userId },
      data: { avatar_url: data.publicUrl, updated_at: new Date() },
    });

    // Best effort: remove the previous avatar so old files don't pile up.
    const marker = `/${this.bucket}/`;
    const oldUrl = user.avatar_url;
    if (oldUrl && oldUrl.includes(`${marker}avatars/`)) {
      const oldPath = oldUrl.split(marker)[1];
      await this.supabase.storage.from(this.bucket).remove([oldPath]);
    }

    return this.getMyProfile(userId);
  }
}