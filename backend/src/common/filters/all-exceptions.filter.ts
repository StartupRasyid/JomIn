import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type { Response, Request } from 'express';

@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger(AllExceptionsFilter.name);

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    // Short reference ID the user/report system can send to admin
    const errorRef = `ERR-${randomUUID().slice(0, 8).toUpperCase()}`;

    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let publicMessage = 'Something went wrong. Please try again later.';

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const res = exception.getResponse();

      // Keep intentional 4xx messages short & clear; mask all 5xx details
      if (status < 500) {
        if (typeof res === 'string') {
          publicMessage = res;
        } else if (typeof res === 'object' && res !== null && 'message' in res) {
          const msg = (res as { message: string | string[] }).message;
          publicMessage = Array.isArray(msg) ? msg[0] : String(msg);
        }
      }
    }

    // Log full details ONLY on the server side
    this.logger.error(
      `[${errorRef}] ${request.method} ${request.url} -> ${status}`,
      exception instanceof Error ? exception.stack : String(exception),
    );

    response.status(status).json({
      statusCode: status,
      message: publicMessage,
      errorRef,
    });
  }
}