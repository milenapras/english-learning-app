import {
  Controller,
  Post,
  Get,
  Body,
  Param,
  UseGuards,
  Req,
  BadRequestException,
} from "@nestjs/common";
import { AuthGuard } from "@nestjs/passport";
import { Request } from "express";
import { StudySessionsService } from "./study-sessions.service";
import { CreateStudySessionDto } from "./dto/create-study-session.dto";
import { SubmitAnswerDto } from "./dto/submit-answer.dto";

type AuthenticatedRequest = Request & {
  user: { userId: number; email: string };
};

@Controller("study-sessions")
@UseGuards(AuthGuard("jwt"))
export class StudySessionsController {
  constructor(private readonly studySessionsService: StudySessionsService) {}

  @Post()
  create(@Req() req: AuthenticatedRequest, @Body() dto: CreateStudySessionDto) {
    return this.studySessionsService.create(req.user.userId, dto);
  }

  @Get()
  findAll(@Req() req: AuthenticatedRequest) {
    return this.studySessionsService.findAll(req.user.userId);
  }

  @Get("stats")
  getStats(@Req() req: AuthenticatedRequest) {
    return this.studySessionsService.getStats(req.user.userId);
  }

  @Get(":id")
  findOne(
    @Req() req: AuthenticatedRequest,
    @Param("id") id: string,
  ) {
    if (!/^[1-9]\d*$/.test(id)) {
      throw new BadRequestException(
        "Session ID must be a positive integer",
      );
    }

    return this.studySessionsService.findOne(
      req.user.userId,
      BigInt(id),
    );
  }

  @Post(":id/answers")
  submitAnswer(
    @Req() req: AuthenticatedRequest,
    @Param("id") id: string,
    @Body() dto: SubmitAnswerDto,
  ) {
    if (!/^[1-9]\d*$/.test(id)) {
      throw new BadRequestException("Session ID must be a positive integer");
    }

    return this.studySessionsService.submitAnswer(
      req.user.userId,
      BigInt(id),
      dto,
    );
  }

  @Post(":id/skip-unavailable")
  skipUnavailable(
    @Req() req: AuthenticatedRequest,
    @Param("id") id: string,
  ) {
    if (!/^[1-9]\d*$/.test(id)) {
      throw new BadRequestException("Session ID must be a positive integer");
    }

    return this.studySessionsService.skipUnavailable(
      req.user.userId,
      BigInt(id),
    );
  }

  @Post(":id/complete")
  complete(@Req() req: AuthenticatedRequest, @Param("id") id: string) {
    if (!/^[1-9]\d*$/.test(id)) {
      throw new BadRequestException("Session ID must be a positive integer");
    }

    return this.studySessionsService.complete(req.user.userId, BigInt(id));
  }
}
