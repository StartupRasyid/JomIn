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
import { UpdateInterestsDto } from './dto/update-interests.dto.js';
import 'multer';

const AVATAR_TYPES: Record<string, string> = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
};

type ActivityItem = {
  type: 'like' | 'save' | 'comment';
  eventId: string;
  eventTitle: string;
  content: string | null;
  createdAt: Date | null;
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
    const recent = {
      orderBy: { created_at: 'desc' },
      take: 5,
    } as const;
    const eventInfo = {
      events: { select: { event_id: true, title: true } },
    } as const;

    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: {
        user_id: true,
        full_name: true,
        faculty: true,
        year_of_study: true,
        role: true,
        avatar_url: true,
        banner_url: true,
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
        student_interests: {
          select: { interests: { select: { interest_id: true, name: true } } },
        },
        event_likes: {
          ...recent,
          select: { created_at: true, ...eventInfo },
        },
        event_wishlists: {
          ...recent,
          select: { created_at: true, ...eventInfo },
        },
        event_comments: {
          ...recent,
          select: {
            comment_id: true,
            content: true,
            created_at: true,
            ...eventInfo,
          },
        },
        _count: {
          select: {
            event_likes: true,
            event_wishlists: true,
            event_comments: true,
          },
        },
      },
    });

    if (!user) {
      throw new NotFoundException('User not found');
    }

    const activity: ActivityItem[] = [
      ...user.event_likes.map((l) => ({
        type: 'like' as const,
        eventId: l.events.event_id,
        eventTitle: l.events.title,
        content: null,
        createdAt: l.created_at,
      })),
      ...user.event_wishlists.map((w) => ({
        type: 'save' as const,
        eventId: w.events.event_id,
        eventTitle: w.events.title,
        content: null,
        createdAt: w.created_at,
      })),
      ...user.event_comments.map((c) => ({
        type: 'comment' as const,
        eventId: c.events.event_id,
        eventTitle: c.events.title,
        content: c.content,
        createdAt: c.created_at,
      })),
    ]
      .sort(
        (a, b) =>
          (b.createdAt?.getTime() ?? 0) - (a.createdAt?.getTime() ?? 0),
      )
      .slice(0, 5);

    return {
      userId: user.user_id,
      fullName: user.full_name,
      faculty: user.faculty,
      yearOfStudy: user.year_of_study,
      role: user.role,
      avatarUrl: user.avatar_url,
      bannerUrl: user.banner_url,
      bio: user.student_profiles?.bio ?? null,
      postCount: user.events.length,
      followersCount: 0,
      followingCount: 0,
      savedCount: user._count.event_wishlists,
      likedCount: user._count.event_likes,
      commentCount: user._count.event_comments,
      interests: user.student_interests.map((si) => ({
        interestId: si.interests.interest_id,
        name: si.interests.name,
      })),
      recentActivity: activity,
      latestComments: user.event_comments.slice(0, 3).map((c) => ({
        commentId: c.comment_id,
        eventId: c.events.event_id,
        eventTitle: c.events.title,
        content: c.content,
        createdAt: c.created_at,
      })),
      posts: user.events.map((e) => ({
        eventId: e.event_id,
        title: e.title,
        mediaUrl: e.media_url,
        mediaType: e.media_type,
      })),
    };
  }
  async getPublicProfile(userId: string) {
    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: {
        user_id: true,
        full_name: true,
        faculty: true,
        year_of_study: true,
        role: true,
        avatar_url: true,
        banner_url: true,
        student_profiles: { select: { bio: true } },
        student_interests: {
          select: { interests: { select: { interest_id: true, name: true } } },
        },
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

    // Saved, liked and comments stay private. Only organisers show posts.
    const isOrganizer = user.role === 'organizer';

    return {
      userId: user.user_id,
      fullName: user.full_name,
      faculty: user.faculty,
      yearOfStudy: user.year_of_study,
      role: user.role,
      avatarUrl: user.avatar_url,
      bannerUrl: user.banner_url,
      bio: user.student_profiles?.bio ?? null,
      interests: user.student_interests.map((si) => ({
        interestId: si.interests.interest_id,
        name: si.interests.name,
      })),
      postCount: isOrganizer ? user.events.length : 0,
      followersCount: 0,
      posts: isOrganizer
        ? user.events.map((e) => ({
            eventId: e.event_id,
            title: e.title,
            mediaUrl: e.media_url,
            mediaType: e.media_type,
          }))
        : [],
    };
  }

  async updateMyInterests(userId: string, dto: UpdateInterestsDto) {
    const interestIds = [...new Set(dto.interestIds)];

    const valid = await this.prisma.interests.findMany({
      where: { interest_id: { in: interestIds } },
      select: { interest_id: true },
    });
    if (valid.length !== interestIds.length) {
      throw new BadRequestException(
        'One or more selected interests are invalid.',
      );
    }

    await this.prisma.$transaction([
      this.prisma.student_interests.deleteMany({ where: { user_id: userId } }),
      this.prisma.student_interests.createMany({
        data: interestIds.map((interestId) => ({
          user_id: userId,
          interest_id: interestId,
        })),
        skipDuplicates: true,
      }),
    ]);

    return this.getMyProfile(userId);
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

    const userUpdateData: {
      full_name?: string;
      faculty?: string | null;
      year_of_study?: number | null;
      updated_at?: Date;
    } = {};

    if (fullName) {
      userUpdateData.full_name = fullName;
    }
    if (dto.faculty !== undefined) {
      userUpdateData.faculty = dto.faculty.trim() || null;
    }
    if (dto.yearOfStudy !== undefined) {
      userUpdateData.year_of_study = dto.yearOfStudy;
    }

    await this.prisma.$transaction(async (tx) => {
      if (Object.keys(userUpdateData).length > 0) {
        userUpdateData.updated_at = new Date();
        await tx.users.update({
          where: { user_id: userId },
          data: userUpdateData,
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
  
  async getSavedEvents(userId: string) {
    const rows = await this.prisma.event_wishlists.findMany({
      where: { user_id: userId },
      orderBy: { created_at: 'desc' },
      select: {
        created_at: true,
        events: {
          select: {
            event_id: true,
            title: true,
            media_url: true,
            media_type: true,
            location: true,
            start_time: true,
            users: { select: { full_name: true } },
          },
        },
      },
    });

    return rows.map((r) => ({
      eventId: r.events.event_id,
      title: r.events.title,
      mediaUrl: r.events.media_url,
      mediaType: r.events.media_type,
      location: r.events.location,
      startTime: r.events.start_time,
      organizerName: r.events.users.full_name,
      savedAt: r.created_at,
    }));
  }

  async saveEvent(userId: string, eventId: string) {
    const event = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: { event_id: true },
    });
    if (!event) {
      throw new NotFoundException('Event not found');
    }

    await this.prisma.event_wishlists.upsert({
      where: { user_id_event_id: { user_id: userId, event_id: eventId } },
      create: { user_id: userId, event_id: eventId },
      update: {},
    });
    return { saved: true };
  }

  async unsaveEvent(userId: string, eventId: string) {
    await this.prisma.event_wishlists.deleteMany({
      where: { user_id: userId, event_id: eventId },
    });
    return { saved: false };
  }

  async uploadBanner(userId: string, file: Express.Multer.File) {
    if (!file) {
      throw new BadRequestException('No image file provided.');
    }
    const ext = AVATAR_TYPES[file.mimetype];
    if (!ext) {
      throw new BadRequestException('Banner must be a JPG, PNG or WebP image.');
    }

    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: { banner_url: true },
    });
    if (!user) {
      throw new NotFoundException('User not found');
    }

    const filePath = `banners/${userId}/${randomUUID()}${ext}`;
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
      data: { banner_url: data.publicUrl, updated_at: new Date() },
    });

    await this.removeStoredImage(user.banner_url, 'banners');
    return this.getMyProfile(userId);
  }

  async removeBanner(userId: string) {
    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: { banner_url: true },
    });
    if (!user) {
      throw new NotFoundException('User not found');
    }

    await this.prisma.users.update({
      where: { user_id: userId },
      data: { banner_url: null, updated_at: new Date() },
    });

    await this.removeStoredImage(user.banner_url, 'banners');
    return this.getMyProfile(userId);
  }

  // Best effort: delete an old file from storage so files don't pile up.
  private async removeStoredImage(url: string | null, folder: string) {
    const marker = `/${this.bucket}/`;
    if (url && url.includes(`${marker}${folder}/`)) {
      const path = url.split(marker)[1];
      await this.supabase.storage.from(this.bucket).remove([path]);
    }
  }
}