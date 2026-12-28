// Pure scoring logic for the "For you" feed.

export const RANKING_WEIGHTS = {
  personalised: { category: 0.4, recency: 0.25, popularity: 0.35 },
  generic: { category: 0, recency: 0.4, popularity: 0.6 },
} as const;

export const RECENCY_HALF_LIFE_DAYS = 7;
export const ENDED_EVENT_FACTOR = 0.25;

export interface RankableEvent {
  interestIds: string[];
  likes: number;
  comments: number;
  wishlists: number;
  createdAt: Date;
  endTime: Date;
}

export interface EventScore {
  score: number;
  category: number;
  recency: number;
  popularity: number;
}

export function rawPopularity(
  e: Pick<RankableEvent, 'likes' | 'comments' | 'wishlists'>,
) {
  return e.likes + 2 * e.comments + 3 * e.wishlists;
}

export function scoreEvents(
  events: RankableEvent[],
  userInterestIds: ReadonlySet<string>,
  now: Date = new Date(),
): EventScore[] {
  const raws = events.map(rawPopularity);
  const maxRaw = Math.max(0, ...raws);
  const weights =
    userInterestIds.size > 0
      ? RANKING_WEIGHTS.personalised
      : RANKING_WEIGHTS.generic;

  return events.map((e, i) => {
    const category = e.interestIds.some((id) => userInterestIds.has(id)) ? 1 : 0;

    const ageDays = Math.max(
      0,
      (now.getTime() - e.createdAt.getTime()) / 86_400_000,
    );
    const recency = Math.pow(0.5, ageDays / RECENCY_HALF_LIFE_DAYS);

    const popularity = maxRaw > 0 ? Math.log1p(raws[i]) / Math.log1p(maxRaw) : 0;

    const ended = e.endTime.getTime() < now.getTime();
    const score =
      (weights.category * category +
        weights.recency * recency +
        weights.popularity * popularity) *
      (ended ? ENDED_EVENT_FACTOR : 1);

    return { score, category, recency, popularity };
  });
}