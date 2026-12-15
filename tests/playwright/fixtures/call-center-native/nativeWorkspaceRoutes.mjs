// Reuse actual product routes and their unchanged capability metadata.
// Resolving a workspace link never mounts the webphone or initializes SIP.
import { routes as searchRoutes } from 'dashboard/modules/search/search.routes';
import { routes as webphoneRoutes } from 'dashboard/routes/dashboard/webphone/routes';

export const nativeWorkspaceRoutes = [...searchRoutes, ...webphoneRoutes];

export const isNativeWorkspaceRoute = route =>
  nativeWorkspaceRoutes.some(candidate => candidate.name === route.name);
