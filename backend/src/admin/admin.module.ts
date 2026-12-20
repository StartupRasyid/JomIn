import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller.js';
import { AdminService } from './admin.service.js';
import { ReportsController } from './reports.controller.js';
import { AuthModule } from '../auth/auth.module.js';
import { AdminOnlyGuard } from './admin-only.guard.js';
import { ProfileModule } from '../profile/profile.module.js';
@Module({ imports: [AuthModule, ProfileModule], controllers: [AdminController, ReportsController], providers: [AdminService, AdminOnlyGuard] })
export class AdminModule {}
