import { Body, Controller, HttpCode, Post, Req } from '@nestjs/common';
import { Request } from 'express';
import { z } from 'zod';
import { CurrentUser, parse, Public } from '../common/http';
import { UserDoc } from '../core/types';
import { AuthService } from './auth.service';

export const zUsername = z
  .string()
  .trim()
  .toLowerCase()
  .regex(/^[a-z0-9_.]{3,30}$/, 'must be 3-30 characters: letters, digits, "_" or "."');

export const zPassword = z.string().min(8, 'must be at least 8 characters').max(128);

export const zDateOfBirth = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/, 'must be YYYY-MM-DD')
  .transform((s) => new Date(`${s}T00:00:00.000Z`))
  .refine((d) => !Number.isNaN(d.getTime()) && d < new Date() && d.getUTCFullYear() >= 1900, 'must be a real past date');

@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public()
  @Post('register')
  register(@Body() body: unknown) {
    const dto = parse(z.object({ username: zUsername, password: zPassword, date_of_birth: zDateOfBirth }), body);
    return this.auth.register(dto.username, dto.password, dto.date_of_birth);
  }

  @Public()
  @Post('login')
  @HttpCode(200)
  login(@Body() body: unknown, @Req() req: Request) {
    const dto = parse(z.object({ username: z.string().trim().toLowerCase().min(1).max(64), password: z.string().min(1).max(128) }), body);
    return this.auth.login(dto.username, dto.password, req.ip ?? 'unknown');
  }

  @Public()
  @Post('google')
  @HttpCode(200)
  google(@Body() body: unknown) {
    const dto = parse(
      z.object({ id_token: z.string().min(1), username: zUsername.optional(), date_of_birth: zDateOfBirth.optional() }),
      body,
    );
    return this.auth.googleSignIn(dto.id_token, dto.username, dto.date_of_birth);
  }

  @Public()
  @Post('refresh')
  @HttpCode(200)
  refresh(@Body() body: unknown) {
    const dto = parse(z.object({ refresh_token: z.string().min(1) }), body);
    return this.auth.refresh(dto.refresh_token);
  }

  @Post('logout')
  @HttpCode(204)
  async logout(@CurrentUser() user: UserDoc, @Body() body: unknown): Promise<void> {
    const dto = parse(z.object({ refresh_token: z.string().min(1) }), body);
    await this.auth.logout(user._id, dto.refresh_token);
  }
}
