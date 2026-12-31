import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { EmailService } from '../auth/email.service.js';

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly emailService: EmailService,
  ) {}
  async overview() {
    const since = new Date(Date.now() - 30 * 86400000);
    const [users, organizers, posts, pendingPosts, reports, views, likes, comments, saves] = await Promise.all([
      this.prisma.users.count(),
      this.prisma.users.count({ where: { role: 'organizer' } }),
      this.prisma.events.count(),
      this.prisma.events.count({ where: { status: 'pending' } }),
      this.prisma.reports.count({ where: { status: 'open' } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'view', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'like', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'comment', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'save', timestamp: { gte: since } } }),
    ]);
    return { users, organizers, posts, pendingPosts, openReports: reports, traffic30d: views, engagement30d: likes + comments + saves };
  }
  async organizations() {
    const rows = await this.prisma.users.findMany({
      where: {
        OR: [{ role: 'organizer' }, { organization_application: { isNot: null } }],
        organization_review_status: { not: 'rejected' },
      },
      select: { user_id: true, full_name: true, email: true, role: true, organization_approved: true,
        organization_suspended: true, organization_review_status: true, organization_review_reason: true,
        organization_suspension_reason: true, warning_count: true, created_at: true,
        organization_application: true }, orderBy: { created_at: 'desc' },
    });
    return rows.map(({ organization_application: app, ...user }) => ({
      ...user, organization_application: app
        ? { organiser_name: app.organiser_name, organisation_type: app.organisation_type,
          description: app.description, affiliation: app.affiliation, representative_role: app.representative_role, contact_email: app.contact_email,
          proof_url: app.proof_url, has_file: !!app.proof_path, status: app.status, submitted_at: app.submitted_at }
        : null,
    }));
  }
  users() { return this.prisma.users.findMany({ where: { role: { not: 'admin' } }, select: { user_id: true, full_name: true, email: true, role: true, is_verified: true, faculty: true, year_of_study: true, is_banned: true, ban_reason: true, warning_count: true, created_at: true }, orderBy: { created_at: 'desc' }, take: 200 }); }
  posts() {
    return this.prisma.events.findMany({
      select: {
        event_id: true,
        title: true,
        description: true,
        media_url: true,
        status: true,
        rejection_reason: true,
        created_at: true,
        users: { select: { full_name: true, email: true } },
        _count: { select: { event_likes: true, event_comments: true } },
      },
      orderBy: { created_at: 'desc' },
      take: 200,
    });
  }
  reports() { return this.prisma.reports.findMany({ where: { status: 'open' }, include: { reporter: { select: { full_name: true, email: true } }, event: { select: { event_id: true, title: true } }, comment: { select: { comment_id: true, content: true, users: { select: { user_id: true, full_name: true } } } } }, orderBy: { created_at: 'asc' } }); }
  async createReport(reporterId: string, eventId: string | undefined, reason: string, commentId?: string) {
    let targetEventId = eventId;
    if (commentId) {
      // Reporting a comment: take the post from the comment itself.
      const comment = await this.prisma.event_comments.findUnique({ where: { comment_id: commentId }, select: { event_id: true, user_id: true } });
      if (!comment) throw new NotFoundException('Comment not found.');
      if (comment.user_id === reporterId) throw new BadRequestException('You cannot report your own comment.');
      targetEventId = comment.event_id;
    } else if (eventId) {
      const event = await this.prisma.events.findUnique({ where: { event_id: eventId }, select: { event_id: true } });
      if (!event) throw new NotFoundException('Post not found.');
    }
    return this.prisma.reports.create({ data: { reporter_id: reporterId, event_id: targetEventId, comment_id: commentId, reason: reason.trim() } });
  }
  async reviewReport(id: string, status: 'resolved' | 'dismissed', reviewerId: string) { try { return await this.prisma.reports.update({ where: { report_id: id }, data: { status, reviewer_id: reviewerId, reviewed_at: new Date() } }); } catch { throw new NotFoundException('Report not found.'); } }
  async reviewOrganization(id: string, status: 'approved' | 'rejected' | 'changes_requested' | 'information_requested', reason?: string) {
    return this.prisma.$transaction(async (tx) => {
      const user = await tx.users.findUnique({ where: { user_id: id },
        select: { role: true, is_banned: true, organization_application: true } });
      if (!user || (user.role !== 'organizer' && !user.organization_application))
        throw new NotFoundException('Organization application not found.');
      if (user.role !== 'organizer' && (user.role !== 'student' || user.is_banned))
        throw new BadRequestException('This account cannot be promoted.');
      if (user.role === 'student' && user.organization_application?.status !== 'pending')
        throw new BadRequestException('This application is not awaiting review.');
      if (user.organization_application) {
        await tx.organization_applications.update({ where: { user_id: id },
          data: { status, review_reason: reason?.trim() ?? null } });
      }
      const updated = await tx.users.update({ where: { user_id: id }, data: {
        ...(status === 'approved' ? { role: 'organizer' as const } : {}),
        organization_approved: status === 'approved', organization_review_status: status,
        organization_review_reason: reason?.trim() ?? null,
      }, select: { user_id: true, role: true, organization_approved: true, organization_review_status: true } });
      return updated;
    });
  }
  async suspendOrganization(id: string, reason: string) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: 'organizer' } }); if (!user) throw new NotFoundException('Organization account not found.'); return this.prisma.users.update({ where: { user_id: id }, data: { organization_suspended: true, organization_suspension_reason: reason.trim() } }); }
  async revokeOrganizationSuspension(id: string) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: 'organizer' } }); if (!user) throw new NotFoundException('Organization account not found.'); return this.prisma.users.update({ where: { user_id: id }, data: { organization_suspended: false, organization_suspension_reason: null } }); }
  async ban(id: string, is_banned: boolean, reason?: string) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: { not: 'admin' } } }); if (!user) throw new NotFoundException('User not found.'); return this.prisma.users.update({ where: { user_id: id }, data: { is_banned, ban_reason: is_banned ? reason?.trim() : null } }); }
  async warn(id: string, issuerId: string, reason: string, organization: boolean) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: organization ? 'organizer' : { not: 'admin' } } }); if (!user) throw new NotFoundException('Account not found.'); return this.prisma.$transaction(async (tx) => { const incremented = await tx.users.updateMany({ where: { user_id: id, warning_count: { lt: 3 } }, data: { warning_count: { increment: 1 } } }); if (!incremented.count) throw new BadRequestException('Maximum of 3 warnings reached.'); return tx.admin_warnings.create({ data: { target_id: id, issuer_id: issuerId, reason: reason.trim() } }); }); }
  async deletePost(id: string) { try { await this.prisma.events.delete({ where: { event_id: id } }); return { success: true }; } catch { throw new NotFoundException('Post not found.'); } }
  async approvePost(id: string, reviewerId: string) {
    const post = await this.prisma.events.findUnique({ where: { event_id: id } });
    if (!post) throw new NotFoundException('Post not found.');

    return this.prisma.events.update({
      where: { event_id: id },
      data: {
        status: 'approved',
        rejection_reason: null,
        reviewed_at: new Date(),
        reviewed_by: reviewerId,
      },
      select: { event_id: true, title: true, status: true },
    });
  }

  async rejectPost(id: string, reason: string, reviewerId: string) {
    const post = await this.prisma.events.findUnique({
      where: { event_id: id },
      include: { users: { select: { full_name: true, email: true } } },
    });
    if (!post) throw new NotFoundException('Post not found.');

    const updated = await this.prisma.events.update({
      where: { event_id: id },
      data: {
        status: 'rejected',
        rejection_reason: reason.trim(),
        reviewed_at: new Date(),
        reviewed_by: reviewerId,
      },
      select: { event_id: true, title: true, status: true, rejection_reason: true },
    });

    // Notify organizer by email (non-blocking if SMTP fails)
    try {
      await this.emailService.sendPostRejectedEmail(
        post.users.email,
        post.users.full_name,
        post.title,
        reason.trim(),
      );
    } catch {
      // Keep the rejection saved even if email delivery fails in local dev
    }

    return updated;
  }
}