import {
    ConflictException,
    Injectable,
    UnauthorizedException,
  } from '@nestjs/common';
  import * as argon2 from 'argon2';
  import { PrismaService } from '../prisma/prisma.service';
  import { RegisterDto } from './dto/register.dto';
  import { LoginDto } from './dto/login.dto';
  import { JwtService } from '@nestjs/jwt';
  import { ConfigService } from '@nestjs/config';
  import { createHash, randomUUID } from 'node:crypto';
  import { RefreshTokenDto } from './dto/refresh-token.dto';
  
  
  @Injectable()
  export class AuthService {
    constructor(private readonly prisma: PrismaService,
      private readonly jwtService: JwtService,
      private readonly config: ConfigService,
    ) {}
  
    async register(dto: RegisterDto) {
      const existingUser = await this.prisma.user.findUnique({
        where: { email: dto.email },
      });
  
      if (existingUser) {
        throw new ConflictException(
          'Пользователь с таким email уже существует',
        );
      }
  
      const passwordHash = await argon2.hash(dto.password);
  
      const user = await this.prisma.user.create({
        data: {
          email: dto.email,
          passwordHash,
          displayName: dto.displayName,
        },
        select: {
          id: true,
          email: true,
          displayName: true,
          nativeLanguage: true,
          englishLevel: true,
          createdAt: true,
        },
      });
  
      return user;
    }

    async login(dto: LoginDto) {
      const email = dto.email.trim().toLowerCase();
    
      const user = await this.prisma.user.findUnique({
        where: { email },
      });
    
      if (!user) {
        throw new UnauthorizedException('Неверный email или пароль');
      }
    
      const passwordIsValid = await argon2.verify(
        user.passwordHash,
        dto.password,
      );
    
      if (!passwordIsValid) {
        throw new UnauthorizedException('Неверный email или пароль');
      }
    
      const refreshTokenId = randomUUID();
    
      const accessToken = await this.jwtService.signAsync({
        sub: user.id,
        email: user.email,
      });
    
      const refreshToken = await this.jwtService.signAsync(
        {
          sub: user.id,
          jti: refreshTokenId,
          type: 'refresh',
        },
        {
          secret: this.config.getOrThrow<string>('JWT_REFRESH_SECRET'),
          expiresIn: '7d',
        },
      );
    
      const tokenHash = createHash('sha256')
        .update(refreshToken)
        .digest('hex');
    
      const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
    
      await this.prisma.refreshToken.create({
        data: {
          userId: user.id,
          tokenHash,
          expiresAt,
        },
      });
    
      return {
        accessToken,
        refreshToken,
        user: {
          id: user.id,
          email: user.email,
          displayName: user.displayName,
          nativeLanguage: user.nativeLanguage,
          englishLevel: user.englishLevel,
        },
      };
    }

    private async createTokens(user: {
      id: number;
      email: string;
    }) {
      const refreshTokenId = randomUUID();
    
      const accessToken = await this.jwtService.signAsync({
        sub: user.id,
        email: user.email,
      });
    
      const refreshToken = await this.jwtService.signAsync(
        {
          sub: user.id,
          jti: refreshTokenId,
          type: 'refresh',
        },
        {
          secret: this.config.getOrThrow<string>('JWT_REFRESH_SECRET'),
          expiresIn: '7d',
        },
      );
    
      return {
        accessToken,
        refreshToken,
        tokenHash: createHash('sha256')
          .update(refreshToken)
          .digest('hex'),
        expiresAt: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
      };
    }
    
    async refresh(dto: RefreshTokenDto) {
      let payload: { sub: number; type: string };
    
      try {
        payload = await this.jwtService.verifyAsync(dto.refreshToken, {
          secret: this.config.getOrThrow<string>('JWT_REFRESH_SECRET'),
        });
      } catch {
        throw new UnauthorizedException('Недействительный refresh-токен');
      }
    
      if (
        payload.type !== 'refresh' ||
        !Number.isInteger(payload.sub) ||
        payload.sub <= 0
      ) {
        throw new UnauthorizedException('Недействительный refresh-токен');
      }
    
      const oldTokenHash = createHash('sha256')
        .update(dto.refreshToken)
        .digest('hex');
    
      const storedToken = await this.prisma.refreshToken.findUnique({
        where: { tokenHash: oldTokenHash },
      });
    
      if (
        !storedToken ||
        storedToken.userId !== payload.sub ||
        storedToken.revokedAt ||
        storedToken.expiresAt <= new Date()
      ) {
        throw new UnauthorizedException('Refresh-токен истёк или отозван');
      }
    
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
        select: { id: true, email: true },
      });
    
      if (!user) {
        throw new UnauthorizedException('Пользователь не найден');
      }
    
      const tokens = await this.createTokens(user);
    
      const rotated = await this.prisma.$transaction(async (tx) => {
        const result = await tx.refreshToken.updateMany({
          where: {
            id: storedToken.id,
            revokedAt: null,
            expiresAt: { gt: new Date() },
          },
          data: { revokedAt: new Date() },
        });
    
        if (result.count !== 1) {
          return false;
        }
    
        await tx.refreshToken.create({
          data: {
            userId: user.id,
            tokenHash: tokens.tokenHash,
            expiresAt: tokens.expiresAt,
          },
        });
    
        return true;
      });
    
      if (!rotated) {
        throw new UnauthorizedException('Refresh-токен уже использован');
      }
    
      return {
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      };
    }
    
    async logout(dto: RefreshTokenDto) {
      const tokenHash = createHash('sha256')
        .update(dto.refreshToken)
        .digest('hex');
    
      await this.prisma.refreshToken.updateMany({
        where: {
          tokenHash,
          revokedAt: null,
        },
        data: {
          revokedAt: new Date(),
        },
      });
    
      return { message: 'Выход выполнен' };
    }
  }