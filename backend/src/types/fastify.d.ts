import type { FastifyInstance, FastifyRequest, RouteGenericInterface } from 'fastify';
import type { ZodTypeProvider } from 'fastify-type-provider-zod';

declare module 'fastify-type-provider-zod' {
  export type FastifyZodInstance = FastifyInstance<
    any,
    any,
    any,
    any,
    ZodTypeProvider
  >;
}

export interface AuthenticatedRequest<T extends RouteGenericInterface = RouteGenericInterface> extends FastifyRequest<T> {
  user: {
    id: string;
    email: string;
    subscriptionTier: string;
    deviceId?: string;
    tokenId: string;
  };
}