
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
import { FindStudyWordsQueryDto } from './dto/find-study-words-query.dto';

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
    @Query() query: FindStudyWordsQueryDto,
  ) {
    return this.studyWordsService.findAll(
      req.user.userId,
      query.page,
      query.limit,
      query.search,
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
