import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { randomUUID } from 'crypto';
import { extname } from 'path';
import { media_type_enum, sticker_type } from '../generated/prisma/enums.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateEventDto } from './dto/create-event.dto.js';
import { UpdateEventDto } from './dto/update-event.dto.js';
import { scoreEvents } from './event-ranking.js';
import 'multer';

@Injectable()
export class EventsService {
  private readonly supabase: SupabaseClient;
  private readonly bucket = 'event-media';

  private readonly postSelect = {
    event_id: true,
    organizer_id: true,
    template_id: true,
    title: true,
    description: true,
    media_url: true,
    media_type: true,
    location: true,
    start_time: true,
    end_time: true,
    created_at: true,
    users: { select: { full_name: true } },
    event_interests: {
      select: { interest_id: true, interests: { select: { name: true } } },
    },
    event_stickers: {
      select: {
        sticker_id: true,
        type: true,
        label: true,
        target_url: true,
        popup_content: true,
        pos_x: true,
        pos_y: true,
      },
    },
    _count: {
      select: { event_likes: true, event_comments: true, event_wishlists: true },
    },
  } as const;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {
    this.supabase = createClient(
      this.config.getOrThrow<string>('SUPABASE_URL'),
      this.config.getOrThrow<string>('SUPABASE_SERVICE_ROLE_KEY'),
    );
  }

  /**
   * Feed ranked for the signed-in student (guests get a generic ranking).
   * Score = category match + recency + popularity, see event-ranking.ts.
   */
  async list(userId?: string) {
    const [posts, mine] = await Promise.all([
      this.prisma.events.findMany({
        where: {
          status: 'approved',
          users: {
            organization_approved: true,
            organization_suspended: false,
            is_banned: false,
          },
        },
        orderBy: [{ created_at: 'desc' }, { start_time: 'asc' }],
        select: this.postSelect,
      }),
      userId
        ? this.prisma.student_interests.findMany({
            where: { user_id: userId },
            select: { interest_id: true },
          })
        : Promise.resolve([] as { interest_id: string }[]),
    ]);

    const myInterestIds = new Set(mine.map((m) => m.interest_id));
    const scores = scoreEvents(
      posts.map((p) => ({
        interestIds: p.event_interests.map((ei) => ei.interest_id),
        likes: p._count.event_likes,
        comments: p._count.event_comments,
        wishlists: p._count.event_wishlists,
        createdAt: p.created_at ?? p.start_time,
        endTime: p.end_time,
      })),
      myInterestIds,
    );

    return posts
      .map((post, i) => ({
        post,
        score: scores[i].score,
        matched: post.event_interests
          .filter((ei) => myInterestIds.has(ei.interest_id))
          .map((ei) => ei.interests.name),
      }))
      .sort(
        (a, b) =>
          b.score - a.score ||
          a.post.start_time.getTime() - b.post.start_time.getTime(),
      )
      .map(({ post, score, matched }) => ({
        ...this.toPost(post),
        score: Math.round(score * 1000) / 1000,
        matchedInterests: matched,
      }));
  }

  async get(eventId: string) {
    const post = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: this.postSelect,
    });

    if (!post) throw new NotFoundException('Event post not found.');
    return this.toPost(post);
  }

  async uploadMedia(file: Express.Multer.File) {
    if (!file) {
      throw new BadRequestException('No media file provided.');
    }

    const isVideo = file.mimetype.startsWith('video/');
    const isImage = file.mimetype.startsWith('image/');
    if (!isImage && !isVideo) {
      throw new BadRequestException('Only image or video files are allowed.');
    }

    const ext = extname(file.originalname) || (isVideo ? '.mp4' : '.jpg');
    const filePath = `${isVideo ? 'videos' : 'posters'}/${randomUUID()}${ext}`;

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

    return {
      mediaUrl: data.publicUrl,
      mediaType: isVideo ? 'video' : 'image',
    };
  }

  async createEvent(organizerId: string, dto: CreateEventDto) {
    const organizer = await this.prisma.users.findUnique({
      where: { user_id: organizerId },
      select: { role: true, is_banned: true, organization_approved: true, organization_suspended: true },
    });
    if (!organizer || organizer.role !== 'organizer' || organizer.is_banned || !organizer.organization_approved || organizer.organization_suspended) {
      throw new ForbiddenException('An approved, active organization account is required to publish posts.');
    }
    const start = new Date(dto.startTime);
    const end = new Date(dto.endTime);
    if (end <= start) {
      throw new BadRequestException('End time must be after start time.');
    }

    const stickerRows = (dto.stickers ?? []).map((s) => ({
      type: s.type as sticker_type,
      label: s.label.trim(),
      target_url: s.targetUrl?.trim() || null,
      popup_content: s.popupContent?.trim() || null,
      pos_x: s.posX ?? null,
      pos_y: s.posY ?? null,
    }));

    const regUrl = dto.registrationUrl?.trim();
    if (
      regUrl &&
      !stickerRows.some(
        (s) => s.type === sticker_type.registration_link && s.target_url,
      )
    ) {
      stickerRows.push({
        type: sticker_type.registration_link,
        label: 'Register',
        target_url: regUrl,
        popup_content: null,
        pos_x: null,
        pos_y: null,
      });
    }

    return this.prisma.events.create({
      data: {
        organizer_id: organizerId,
        title: dto.title.trim(),
        description: dto.description.trim(),
        media_url: dto.mediaUrl,
        media_type: dto.mediaType,
        template_id: dto.templateId,
        location: dto.location?.trim(),
        start_time: start,
        end_time: end,
        ...(!!dto.category?.trim() && {
          event_interests: { create: [this.categoryLink(dto.category)] },
        }),
        ...(stickerRows.length > 0 && {
          event_stickers: { create: stickerRows },
        }),
        status: 'pending',
      },
      select: this.postSelect,
    });
  }

  async getFeed(options: {
    userId?: string;
    limit?: number;
    cursor?: string;
  }) {
    const take = Math.min(Math.max(options.limit ?? 10, 1), 30);

    // SS-97: Exclude events already viewed by this user
    let seenEventIds: string[] = [];
    if (options.userId) {
      const seen = await this.prisma.event_analytics_logs.findMany({
        where: {
          user_id: options.userId,
          action_type: 'view',
        },
        select: { event_id: true },
        distinct: ['event_id'],
      });
      seenEventIds = seen.map((row) => row.event_id);
    }

    const posts = await this.prisma.events.findMany({
      where: {
        // SS-94: Approved, active, non-banned organizers only
        users: {
          organization_approved: true,
          organization_suspended: false,
          is_banned: false,
        },
        ...(seenEventIds.length > 0
          ? { event_id: { notIn: seenEventIds } }
          : {}),
      },
      orderBy: [{ created_at: 'desc' }, { event_id: 'desc' }],
      take: take + 1,
      ...(options.cursor
        ? {
            cursor: { event_id: options.cursor },
            skip: 1,
          }
        : {}),
      select: this.postSelect,
    });

    const hasMore = posts.length > take;
    const pageItems = hasMore ? posts.slice(0, take) : posts;
    const nextCursor = hasMore
      ? pageItems[pageItems.length - 1].event_id
      : null;

    return {
      items: pageItems.map((post) => this.toPost(post)),
      nextCursor,
      hasMore,
    };
  }

  async markViewed(eventId: string, userId: string) {
    const exists = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: { event_id: true },
    });
    if (!exists) {
      throw new NotFoundException('Event post not found.');
    }

    // Avoid duplicate 'view' rows for the same user + event
    const alreadySeen = await this.prisma.event_analytics_logs.findFirst({
      where: {
        event_id: eventId,
        user_id: userId,
        action_type: 'view',
      },
      select: { log_id: true },
    });

    if (!alreadySeen) {
      await this.prisma.event_analytics_logs.create({
        data: {
          event_id: eventId,
          user_id: userId,
          action_type: 'view',
        },
      });
    }

    return { seen: true };
  }

  async updateEvent(eventId: string, organizerId: string, dto: UpdateEventDto) {
    const existing = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: { organizer_id: true, start_time: true, end_time: true },
    });

    if (!existing) {
      throw new NotFoundException('Event post not found.');
    }
    if (existing.organizer_id !== organizerId) {
      throw new ForbiddenException('You can only edit your own event posts.');
    }

    const start = dto.startTime ? new Date(dto.startTime) : existing.start_time;
    const end = dto.endTime ? new Date(dto.endTime) : existing.end_time;
    if (end <= start) {
      throw new BadRequestException('End time must be after start time.');
    }

    const updated = await this.prisma.events.update({
      where: { event_id: eventId },
      data: {
        ...(dto.title !== undefined && { title: dto.title.trim() }),
        ...(dto.description !== undefined && {
          description: dto.description.trim(),
        }),
        ...(dto.mediaUrl !== undefined && { media_url: dto.mediaUrl }),
        ...(dto.mediaType !== undefined && { media_type: dto.mediaType }),
        ...(dto.templateId !== undefined && { template_id: dto.templateId }),
        ...(dto.location !== undefined && { location: dto.location.trim() }),
        ...(dto.startTime !== undefined && { start_time: start }),
        ...(dto.endTime !== undefined && { end_time: end }),
        ...(dto.category !== undefined && {
          event_interests: {
            deleteMany: {},
            ...(dto.category.trim() !== '' && {
              create: [this.categoryLink(dto.category)],
            }),
          },
        }),
      },
      select: this.postSelect,
    });

    return this.toPost(updated);
  }

  async deleteEvent(eventId: string, organizerId: string) {
    const existing = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: { organizer_id: true, media_url: true },
    });

    if (!existing) {
      throw new NotFoundException('Event post not found.');
    }
    if (existing.organizer_id !== organizerId) {
      throw new ForbiddenException('You can only delete your own event posts.');
    }

    await this.prisma.events.delete({
      where: { event_id: eventId },
    });

    const marker = `/storage/v1/object/public/${this.bucket}/`;
    const idx = existing.media_url.indexOf(marker);
    if (idx !== -1) {
      const storagePath = existing.media_url.slice(idx + marker.length);
      await this.supabase.storage.from(this.bucket).remove([storagePath]);
    }

    return { deleted: true, id: eventId };
  }

  /** Category = interest of the same name (created on first use). */
  private categoryLink(category: string) {
    const name = category.trim();
    return {
      interests: {
        connectOrCreate: { where: { name }, create: { name } },
      },
    };
  }

  private toPost(post: {
    event_id: string;
    organizer_id: string;
    template_id: string | null;
    title: string;
    description: string;
    media_url: string;
    media_type: media_type_enum | null;
    location: string | null;
    start_time: Date;
    end_time: Date;
    created_at: Date | null;
    users: { full_name: string };
    event_interests: { interest_id: string; interests: { name: string } }[];
    
    _count: {
      event_likes: number;
      event_comments: number;
      event_wishlists: number;
    };

  event_stickers: {
      sticker_id: string;
      type: sticker_type;
      label: string;
      target_url: string | null;
      popup_content: string | null;
      pos_x: number | null;
      pos_y: number | null;
    }[];
  }) {
    const regSticker = post.event_stickers.find(
      (s) => s.type === sticker_type.registration_link,
    );

    return {
      id: post.event_id,
      organizerId: post.organizer_id,
      templateId: post.template_id,
      title: post.title,
      description: post.description,
      mediaUrl: post.media_url,
      mediaType: post.media_type,
      location: post.location,
      startTime: post.start_time,
      endTime: post.end_time,
      createdAt: post.created_at,
      organizerName: post.users.full_name,
      category: post.event_interests[0]?.interests.name ?? null,
      registration: regSticker
        ? {
            label: regSticker.label,
            targetUrl: regSticker.target_url,
          }
        : null,
      stickers: post.event_stickers.map((s) => ({
        id: s.sticker_id,
        type: s.type,
        label: s.label,
        targetUrl: s.target_url,
        popupContent: s.popup_content,
        posX: s.pos_x,
        posY: s.pos_y,
      })),
      likeCount: post._count.event_likes,
      commentCount: post._count.event_comments,
    };
  }
}