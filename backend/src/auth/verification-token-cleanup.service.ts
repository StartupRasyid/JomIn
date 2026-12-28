
import { Injectable, Logger } from '@nestjs/common';
import { Cron, CronExpression } from '@nestjs/schedule';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class VerificationTokenCleanupService {
  private readonly logger = new Logger(
    VerificationTokenCleanupService.name,
  );

  constructor(private readonly prisma: PrismaService) {}

  @Cron(CronExpression.EVERY_HOUR)
  async handleExpiredTokens() {
    const now = new Date();

    const [verification, reset] = await Promise.all([
      this.prisma.email_verification_tokens.deleteMany({
        where: { expires_at: { lt: now } },
      }),
      this.prisma.password_reset_tokens.deleteMany({
        where: { expires_at: { lt: now } },
      }),
    ]);

    if (verification.count > 0 || reset.count > 0) {
      this.logger.log(
        `Deleted ${verification.count} expired verification and ${reset.count} expired reset token(s).`,
      );
    }
  }
}
