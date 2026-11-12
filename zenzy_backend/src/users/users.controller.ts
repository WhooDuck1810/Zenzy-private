import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Put, Query } from '@nestjs/common';
import { z } from 'zod';
import { zPassword } from '../auth/auth.controller';
import { AuthService } from '../auth/auth.service';
import { CurrentUser, oid, parse, zUrl } from '../common/http';
import { UserDoc } from '../core/types';
import { UsersService } from './users.service';

@Controller()
export class UsersController {
  constructor(
    private readonly users: UsersService,
    private readonly auth: AuthService,
  ) {}

  @Get('me')
  me(@CurrentUser() user: UserDoc) {
    return this.users.me(user);
  }

  @Patch('me')
  updateMe(@CurrentUser() user: UserDoc, @Body() body: unknown) {
    const dto = parse(
      z
        .object({
          display_name: z.string().trim().min(1).max(50),
          avatar_url: zUrl.nullable(),
          bio: z.string().trim().max(200),
        })
        .partial(),
      body,
    );
    return this.users.updateProfile(user, dto);
  }

  @Put('me/password')
  @HttpCode(204)
  async changePassword(@CurrentUser() user: UserDoc, @Body() body: unknown): Promise<void> {
    const dto = parse(z.object({ current_password: z.string().min(1), new_password: zPassword }), body);
    await this.auth.changePassword(user._id, dto.current_password, dto.new_password);
  }

  @Delete('me')
  @HttpCode(202)
  async deleteMe(@CurrentUser() user: UserDoc, @Body() body: unknown) {
    const dto = parse(z.object({ password: z.string().optional(), id_token: z.string().optional() }), body);
    await this.users.deleteAccount(user, dto.password, dto.id_token);
    return { status: 'DELETION_ACCEPTED' };
  }

  @Put('me/guardian-consent')
  guardianConsent(@CurrentUser() user: UserDoc, @Body() body: unknown) {
    const dto = parse(z.object({ confirmed: z.boolean() }), body);
    return this.users.setGuardianConsent(user, dto.confirmed);
  }

  @Get('users')
  search(@CurrentUser() user: UserDoc, @Query() query: unknown) {
    const dto = parse(z.object({ username: z.string().trim().min(1).max(30) }), query);
    return this.users.search(user, dto.username);
  }

  @Get('users/:user_id')
  profile(@CurrentUser() user: UserDoc, @Param('user_id') userId: string) {
    return this.users.profile(user, oid(userId));
  }
}
