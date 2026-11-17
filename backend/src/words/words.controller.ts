
import {
  Controller,
  Get,
  Post,
  Patch,
  Delete,
  Query,
  Body,
  Req,
  UseGuards,
  Param,
  ParseIntPipe,
} from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';

import { WordsService } from './words.service';
import { FindWordsQueryDto } from './dto/find-words-query.dto';
import { CreateWordDto } from './dto/create-word.dto';
import { CreateMeaningDto } from './dto/create-meaning.dto';
import { UpdateMeaningDto } from './dto/update-meaning.dto';

type AuthenticatedRequest = Request & {
  user: { userId: number; email: string };
};

@Controller('words')
export class WordsController {
  constructor(private readonly wordsService: WordsService) {}

  @Get()
  findAll(@Query() query: FindWordsQueryDto) {
    return this.wordsService.findAll(query);
  }

  @Post()
  @UseGuards(AuthGuard('jwt'))
  create(
    @Req() req: AuthenticatedRequest,
    @Body() dto: CreateWordDto,
  ) {
    return this.wordsService.create(req.user.userId, dto);
  }

  @Post(':wordId/meanings')
  @UseGuards(AuthGuard('jwt'))
  addMeaning(
    @Req() req: AuthenticatedRequest,
    @Param('wordId', ParseIntPipe) wordId: number,
    @Body() dto: CreateMeaningDto,
  ) {
    return this.wordsService.addMeaning(
      req.user.userId,
      wordId,
      dto,
    );
  }

  @Get('my')
  @UseGuards(AuthGuard('jwt'))
  findMyWords(@Req() req: AuthenticatedRequest) {
    return this.wordsService.findMyWords(req.user.userId);
  }

  @Patch('meanings/:meaningId')
  @UseGuards(AuthGuard('jwt'))
  updateMeaning(
    @Req() req: AuthenticatedRequest,
    @Param('meaningId', ParseIntPipe) meaningId: number,
    @Body() dto: UpdateMeaningDto,
  ) {
    return this.wordsService.updateMeaning(
      req.user.userId,
      meaningId,
      dto,
    );
  }

  @Delete('meanings/:meaningId')
  @UseGuards(AuthGuard('jwt'))
  deleteMeaning(
    @Req() req: AuthenticatedRequest,
    @Param('meaningId', ParseIntPipe) meaningId: number,
  ) {
    return this.wordsService.deleteMeaning(req.user.userId, meaningId);
  }
}
