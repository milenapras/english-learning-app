
import {
    Controller,
    Post,
    Get,
    Body,
    Param,
    ParseIntPipe,
    UseGuards,
    Req,
  } from '@nestjs/common';
  import { AuthGuard } from '@nestjs/passport';
  import { Request } from 'express';
  import { StudySessionsService } from './study-sessions.service';
  import { CreateStudySessionDto } from './dto/create-study-session.dto';
  
  type AuthenticatedRequest = Request & {
    user: { userId: number; email: string };
  };
  
  @Controller('study-sessions')
  @UseGuards(AuthGuard('jwt'))
  export class StudySessionsController {
    constructor(
      private readonly studySessionsService: StudySessionsService,
    ) {}
  
    @Post()
    create(
      @Req() req: AuthenticatedRequest,
      @Body() dto: CreateStudySessionDto,
    ) {
      return this.studySessionsService.create(req.user.userId, dto);
    }
  
    @Get(':id')
    findOne(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
    ) {
      return this.studySessionsService.findOne(req.user.userId, BigInt(id));
    }
  }
  