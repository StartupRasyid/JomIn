import { CanActivate, ExecutionContext, ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class AdminOnlyGuard implements CanActivate {
  constructor(private readonly prisma: PrismaService) {}
  async canActivate(context: ExecutionContext) {
    const request = context.switchToHttp().getRequest<{ user?: AuthenticatedUser }>();
    if (!request.user?.userId) throw new UnauthorizedException('Please sign in.');
    const account = await this.prisma.users.findUnique({ where: { user_id: request.user.userId }, select: { role: true, is_banned: true } });
    if (account?.role !== 'admin' || account.is_banned) throw new ForbiddenException('Admin access required.');
    return true;
  }
}
