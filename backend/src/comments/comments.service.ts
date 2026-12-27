import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class CommentsService {
  constructor(private readonly prisma: PrismaService) {}

  private toComment(
    c: {
      comment_id: string;
      content: string;
      created_at: Date | null;
      user_id: string;
      users: { full_name: string; avatar_url: string | null };
    },
    viewerId: string,
  ) {
    return {
      id: c.comment_id,
      content: c.content,
      createdAt: c.created_at,
      userId: c.user_id,
      fullName: c.users.full_name,
      avatarUrl: c.users.avatar_url,
      isMine: c.user_id === viewerId,
    };
  }

  private readonly commentSelect = {
    comment_id: true,
    content: true,
    created_at: true,
    user_id: true,
    users: { select: { full_name: true, avatar_url: true } },
  } as const;

  // Comments are only allowed on approved (visible) events.
  private async assertEventOpen(eventId: string) {
    const event = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: { status: true },
    });
    if (!event || event.status !== 'approved') {
      throw new NotFoundException('Event not found');
    }
  }

  async list(eventId: string, viewerId: string) {
    await this.assertEventOpen(eventId);

    const [rows, total] = await Promise.all([
      this.prisma.event_comments.findMany({
        where: { event_id: eventId },
        orderBy: { created_at: 'desc' },
        take: 100,
        select: this.commentSelect,
      }),
      this.prisma.event_comments.count({ where: { event_id: eventId } }),
    ]);

    return {
      total,
      comments: rows.map((c) => this.toComment(c, viewerId)),
    };
  }

  async create(userId: string, eventId: string, content: string) {
    await this.assertEventOpen(eventId);

    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
      select: { is_banned: true },
    });
    if (!user || user.is_banned) {
      throw new ForbiddenException('You cannot comment right now.');
    }

    const created = await this.prisma.event_comments.create({
      data: { event_id: eventId, user_id: userId, content: content.trim() },
      select: this.commentSelect,
    });
    return this.toComment(created, userId);
  }

  // SS-108: a user can delete only their own comment.
  async remove(userId: string, eventId: string, commentId: string) {
    const comment = await this.prisma.event_comments.findFirst({
      where: { comment_id: commentId, event_id: eventId },
      select: { user_id: true },
    });
    if (!comment) {
      throw new NotFoundException('Comment not found');
    }
    if (comment.user_id !== userId) {
      throw new ForbiddenException('You can only delete your own comments.');
    }

    await this.prisma.event_comments.delete({
      where: { comment_id: commentId },
    });
    return { deleted: true };
  }
}