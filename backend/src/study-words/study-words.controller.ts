
import {
  Controller,
  Get,
  Post,
  Delete,
  Body,
  Query,
  Param,
  ParseIntPipe,
  DefaultValuePipe,
  UseGuards,
  Req,
} from '@nestjs/common';

import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';

import { StudyWordsService } from './study-words.service';
import { AddStudyWordDto } from './dto/add-study-word.dto';

type AuthenticatedRequest = Request & {
  user: { userId: number; email: string };
};

@Controller('study-words')
@UseGuards(AuthGuard('jwt'))
export class StudyWordsController {
  constructor(private readonly studyWordsService: StudyWordsService) {}

  @Get()
  findAll(
    @Req() req: AuthenticatedRequest,
    @Query('page', new DefaultValuePipe(1), ParseIntPipe) page: number,
    @Query('limit', new DefaultValuePipe(20), ParseIntPipe) limit: number,
  ) {
    const safePage = Math.max(1, page);
    const safeLimit = Math.min(100, Math.max(1, limit));

    return this.studyWordsService.findAll(
      req.user.userId,
      safePage,
      safeLimit,
    );
  }

  @Get('due')
  findDue(@Req() req: AuthenticatedRequest) {
    return this.studyWordsService.findDue(req.user.userId);
  }

  @Post()
  add(@Req() req: AuthenticatedRequest, @Body() dto: AddStudyWordDto) {
    return this.studyWordsService.add(req.user.userId, dto.meaningId);
  }

  @Delete(':meaningId')
  remove(
    @Req() req: AuthenticatedRequest,
    @Param('meaningId', ParseIntPipe) meaningId: number,
  ) {
    return this.studyWordsService.remove(req.user.userId, meaningId);
  }
}
