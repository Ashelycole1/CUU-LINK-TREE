export { EventTreeClient, type ImageBody } from "./EventTreeClient";
export { EMAIL_NOT_VERIFIED, NeonAuthSession, authErrorCode, friendlyAuthMessage, type AuthUser, type SessionStore } from "./NeonAuthSession";
export { HttpTransport, type FetchLike, type TransportOptions } from "./HttpTransport";
export { ApiError } from "./ApiError";
export { Format } from "./format";

export { EVENT_CATEGORIES, toCategory, type EventCategory } from "@event-tree/core";

// Re-export the DTO types so apps only need this one package.
export type {
  AddImageInput,
  AnalyticsDayDTO,
  AnalyticsSummaryDTO,
  AppearanceDTO,
  ClaimPageInput,
  CommunityDTO,
  CommunityEventDTO,
  CommunityPageDTO,
  CommunityQuery,
  ButtonStyle,
  FontChoice,
  MeDTO,
  ThemeColors,
  ThemePreset,
  TreeDTO,
  UpdateProfileInput,
  UploadDTO,
  UserDTO,
  CreateEventInput,
  CreateReviewInput,
  EventDTO,
  EventLinkDTO,
  EventLinkKind,
  EventListQuery,
  EventStatus,
  ImageLinkDTO,
  LibraryDTO,
  LibraryImportInput,
  SavedEventDTO,
  ProfileDTO,
  RatingSummaryDTO,
  ReviewDTO,
  SocialLinkDTO,
  SocialPlatform,
  UpdateEventInput,
} from "@event-tree/core";
