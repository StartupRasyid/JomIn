import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';

import { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import { user_role } from '../generated/prisma/enums.js';

@Injectable()
export class OptionalJwtAuthGuard implements CanActivate {
  constructor(private readonly jwtService: JwtService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context
      .switchToHttp()
      .getRequest<{ headers: { authorization?: string }; user?: AuthenticatedUser }>();

    const [type, token] = request.headers.authorization?.split(' ') ?? [];
    if (type !== 'Bearer' || !token) return true;

    try {
      const payload = await this.jwtService.verifyAsync<{
        sub: string;
        role: user_role | null;
      }>(token);
      if (typeof payload.sub === 'string' && payload.sub) {
        request.user = { userId: payload.sub, role: payload.role };
      }
    } catch {
      // A bad or expired token is treated as a guest.
    }
    return true;
  }
}