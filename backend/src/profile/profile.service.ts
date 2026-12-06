import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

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
}