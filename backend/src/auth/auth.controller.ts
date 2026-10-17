import {
    Body,
    Controller,
    HttpCode,
    HttpStatus,
    Post,
    Get,
    Req,
    UseGuards
  } from '@nestjs/common';
  import { AuthService } from './auth.service';
  import { RegisterDto } from './dto/register.dto';
  import { LoginDto } from './dto/login.dto';
  import { RefreshTokenDto } from './dto/refresh-token.dto';
  import { AuthGuard } from '@nestjs/passport';
  
  @Controller('auth')
  export class AuthController {
    constructor(private readonly authService: AuthService) {}
  
    @Post('register')
    @HttpCode(HttpStatus.CREATED)
    register(@Body() dto: RegisterDto) {
      return this.authService.register(dto);
    }

    @Post('login')
    @HttpCode(HttpStatus.OK)
    login(@Body() dto: LoginDto) {
    return this.authService.login(dto);
    }

    @Post('refresh')
    @HttpCode(HttpStatus.OK)
    refresh(@Body() dto: RefreshTokenDto) {
      return this.authService.refresh(dto);
    }

    @Post('logout')
    @HttpCode(HttpStatus.OK)
    logout(@Body() dto: RefreshTokenDto) {
      return this.authService.logout(dto);
    }

    @Get('me')
    @UseGuards(AuthGuard('jwt'))
    getMe(
      @Req()
      req: {
        user: {
          userId: number;
          email: string;
        };
      },
    ) {
      return req.user;
    }
  }
