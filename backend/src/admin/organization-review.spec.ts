import { describe, expect, it, vi } from 'vitest';
import { BadRequestException } from '@nestjs/common';
import { AdminService } from './admin.service.js';

function setup(role: string, status: string, banned = false) {
  const tx = {
    users: {
      findUnique: vi.fn().mockResolvedValue({
        role, is_banned: banned, organization_application: { status },
      }),
      update: vi.fn().mockResolvedValue({}),
    },
    organization_applications: { update: vi.fn().mockResolvedValue({}) },
  };
  const service = new AdminService({
    $transaction: async (fn: (arg: typeof tx) => unknown) => fn(tx),
  } as never);
  return { service, tx };
}

describe('organisation review', () => {
  it('promotes a student only on approval', async () => {
    const { service, tx } = setup('student', 'pending');
    await service.reviewOrganization('student-id', 'approved');
    expect(tx.users.update).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ role: 'organizer', organization_approved: true }),
    }));
    expect(tx.organization_applications.update).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ status: 'approved' }),
    }));
  });

  it('records a request for changes without promoting the student', async () => {
    const { service, tx } = setup('student', 'pending');
    await service.reviewOrganization('student-id', 'changes_requested', 'Add proof');
    const data = tx.users.update.mock.calls[0][0].data;
    expect(data).not.toHaveProperty('role');
    expect(data.organization_approved).toBe(false);
  });

  it('rejects promotion of banned students and applications not pending review', async () => {
    await expect(setup('student', 'pending', true).service.reviewOrganization('id', 'approved'))
      .rejects.toBeInstanceOf(BadRequestException);
    await expect(setup('student', 'rejected').service.reviewOrganization('id', 'approved'))
      .rejects.toBeInstanceOf(BadRequestException);
  });
});
