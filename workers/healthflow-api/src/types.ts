export interface WorkerEnv {
  GEMINI_API_KEY?: string;
  USDA_API_KEY?: string;
  FIREBASE_PROJECT_ID?: string;
  ALLOWED_ORIGINS?: string;
  GEMINI_DEFAULT_MODEL?: string;
  RATE_LIMIT_GEMINI_PER_MIN?: string;
  RATE_LIMIT_USDA_PER_MIN?: string;
}

export interface AuthenticatedUser {
  uid: string;
  emailVerified: boolean;
}

export interface GeminiHistoryTurn {
  fromUser: boolean;
  text: string;
}

export interface ValidatedGeminiRequest {
  question: string;
  dataSummary: string;
  history: GeminiHistoryTurn[];
  completeResponse: boolean;
}

export interface UsdaFoodPayload {
  fdcId: number;
  description: string;
  foodNutrients: Array<{ nutrientId: number; value: number }>;
}
