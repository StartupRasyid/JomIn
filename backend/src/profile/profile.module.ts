import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { ProfileController } from './profile.controller.js';
import { ProfileService } from './profile.service.js';
import { OrganizationApplicationsService } from './organization-applications.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  controllers: [ProfileController],
  providers: [ProfileService, OrganizationApplicationsService],
  exports: [OrganizationApplicationsService],
})
export class ProfileModule {}
