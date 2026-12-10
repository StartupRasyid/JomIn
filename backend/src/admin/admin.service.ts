import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class AdminService {
  constructor(private readonly prisma: PrismaService) {}
  async overview() {
    const since = new Date(Date.now() - 30 * 86400000);
    const [users, organizers, posts, reports, views, likes, comments, saves] = await Promise.all([
      this.prisma.users.count(), this.prisma.users.count({ where: { role: 'organizer' } }), this.prisma.events.count(),
      this.prisma.reports.count({ where: { status: 'open' } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'view', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'like', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'comment', timestamp: { gte: since } } }),
      this.prisma.event_analytics_logs.count({ where: { action_type: 'save', timestamp: { gte: since } } }),
    ]);
    return { users, organizers, posts, openReports: reports, traffic30d: views, engagement30d: likes + comments + saves };
  }
  organizations() { return this.prisma.users.findMany({ where: { role: 'organizer' }, select: { user_id: true, full_name: true, email: true, organization_approved: true, organization_suspended: true, warning_count: true, created_at: true }, orderBy: { created_at: 'desc' } }); }
  users() { return this.prisma.users.findMany({ where: { role: { not: 'admin' } }, select: { user_id: true, full_name: true, email: true, role: true, is_banned: true, warning_count: true, created_at: true }, orderBy: { created_at: 'desc' }, take: 200 }); }
  posts() { return this.prisma.events.findMany({ select: { event_id: true, title: true, created_at: true, users: { select: { full_name: true, email: true } }, _count: { select: { event_likes: true, event_comments: true } } }, orderBy: { created_at: 'desc' }, take: 200 }); }
  reports() { return this.prisma.reports.findMany({ where: { status: 'open' }, include: { reporter: { select: { full_name: true, email: true } }, event: { select: { event_id: true, title: true } } }, orderBy: { created_at: 'asc' } }); }
  async createReport(reporterId: string, eventId: string | undefined, reason: string) { return this.prisma.reports.create({ data: { reporter_id: reporterId, event_id: eventId, reason: reason.trim() } }); }
  async reviewReport(id: string, status: 'resolved' | 'dismissed', reviewerId: string) { try { return await this.prisma.reports.update({ where: { report_id: id }, data: { status, reviewer_id: reviewerId, reviewed_at: new Date() } }); } catch { throw new NotFoundException('Report not found.'); } }
  async organization(id: string, data: { organization_approved?: boolean; organization_suspended?: boolean }) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: 'organizer' } }); if (!user) throw new NotFoundException('Organization account not found.'); return this.prisma.users.update({ where: { user_id: id }, data }); }
  async ban(id: string, is_banned: boolean) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: { not: 'admin' } } }); if (!user) throw new NotFoundException('User not found.'); return this.prisma.users.update({ where: { user_id: id }, data: { is_banned } }); }
  async warn(id: string, issuerId: string, reason: string, organization: boolean) { const user = await this.prisma.users.findFirst({ where: { user_id: id, role: organization ? 'organizer' : { not: 'admin' } } }); if (!user) throw new NotFoundException('Account not found.'); return this.prisma.$transaction(async (tx) => { const incremented = await tx.users.updateMany({ where: { user_id: id, warning_count: { lt: 3 } }, data: { warning_count: { increment: 1 } } }); if (!incremented.count) throw new BadRequestException('Maximum of 3 warnings reached.'); return tx.admin_warnings.create({ data: { target_id: id, issuer_id: issuerId, reason: reason.trim() } }); }); }
  async deletePost(id: string) { try { await this.prisma.events.delete({ where: { event_id: id } }); return { success: true }; } catch { throw new NotFoundException('Post not found.'); } }
}
