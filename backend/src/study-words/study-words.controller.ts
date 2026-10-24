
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
  
    @Post()
    add(
      @Req() req: AuthenticatedRequest,
      @Body() dto: AddStudyWordDto,
    ) {
      return this.studyWordsService.add(req.user.userId, dto.wordId);
    }
  
    @Delete(':wordId')
    remove(
      @Req() req: AuthenticatedRequest,
      @Param('wordId', ParseIntPipe) wordId: number,
    ) {
      return this.studyWordsService.remove(req.user.userId, wordId);
    }
  }
  