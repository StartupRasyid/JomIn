import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';

@Injectable()
export class ProfileService {
  constructor(private readonly prisma: PrismaService) {}

  async getMyProfile(userId: string) {
    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: {
        user_id: true,
        full_name: true,
        faculty: true,
        year_of_study: true,
        role: true,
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
}