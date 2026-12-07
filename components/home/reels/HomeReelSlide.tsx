"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import type { HomeReelsPost } from "@/lib/home/fetchHomeReelsFeed";
import { formatRelativePostedAt } from "@/lib/home/formatRelativePostedAt";
import { isWithinRecentPostsWindow } from "@/lib/home/recentWindow";
import { getPostCardLocationLabel, type GeoPoint } from "@/lib/geo/postCardLocation";
import { formatGuestPostBodyForDisplay } from "@/lib/guest-post/composeBody";
import PostMediaCarousel from "@/components/posts/PostMediaCarousel";
import VibePostCommentSheet from "@/components/comments/VibePostCommentSheet";
import { usePostViewTracking } from "@/lib/home/usePostViewTracking";
import ReelCaption from "@/components/home/reels/ReelCaption";
import {
  FeedCommentIcon,
  FeedContactIcon,
  FeedPinIcon,
  FeedShareIcon,
} from "@/components/icons/FeedActionIcons";
import PostMergeContextBlock from "@/components/posts/PostMergeContextBlock";
import ContactPostSheet from "@/components/matching/ContactPostSheet";
import SafetyActionMenu from "@/components/safety/SafetyActionMenu";
import {
  effectiveMazaruOnPost,
  resolvePostFeedSocialContext,
} from "@/lib/guest-post/postFeedMergeContext";
import { isPostOpenForContact } from "@/lib/profile/buildPostSocialContext";

type HomeReelSlideProps = {
  post: HomeReelsPost;
  tonightTotalCups: number | null;
  contactCount: number;
  commentCount: number;
  contacted: boolean;
  contactLoading: boolean;
  isActive: boolean;
  userLocation: GeoPoint | null;
  onContact: (message: string) => void | Promise<void>;
  viewerCanContact: boolean;
  onContactLoginRequired: () => void;
  onCommentCountChange: (count: number) => void;
};

function authorInitial(name: string | null | undefined) {
  return (name ?? "ゲ").trim().charAt(0).toUpperCase();
}

function ActionButton({
  label,
  caption,
  count,
  onClick,
  disabled,
  children,
}: {
  label: string;
  caption?: string;
  count?: number;
  onClick: () => void;
  disabled?: boolean;
  children: React.ReactNode;
}) {
  return (
    <button
      type="button"
      aria-label={label}
      disabled={disabled}
      onClick={(e) => {
        e.stopPropagation();
        onClick();
      }}
      className="flex flex-col items-center gap-1 disabled:opacity-40"
    >
      <span className="flex h-11 w-11 items-center justify-center rounded-full border border-white/10 bg-black/35 backdrop-blur-md">
        {children}
      </span>
      {count != null && count > 0 ? (
        <span className="text-[10px] font-bold tabular-nums text-white/90">
          {count}
        </span>
      ) : caption ? (
        <span className="max-w-14 text-center text-[9px] font-bold leading-tight text-white/90">
          {caption}
        </span>
      ) : null}
    </button>
  );
}

export default function HomeReelSlide({
  post,
  tonightTotalCups,
  contactCount,
  commentCount,
  contacted,
  contactLoading,
  isActive,
  userLocation,
  onContact,
  viewerCanContact,
  onContactLoginRequired,
  onCommentCountChange,
}: HomeReelSlideProps) {
  const viewRef = usePostViewTracking(post.id);
  const lastTapRef = useRef(0);
  const [commentsOpen, setCommentsOpen] = useState(false);
  const [liveComments, setLiveComments] = useState(commentCount);
  const [contactOpen, setContactOpen] = useState(false);
  const contactAllowed = isPostOpenForContact(post);

  useEffect(() => {
    setLiveComments(commentCount);
  }, [commentCount]);

  const handleSheetCommentCount = useCallback(
    (count: number) => {
      setLiveComments((prev) => (prev === count ? prev : count));
      onCommentCountChange(count);
    },
    [onCommentCountChange],
  );

  const mazaruDisplay = effectiveMazaruOnPost(post);
  const authorSocial = resolvePostFeedSocialContext(post);

  const shop = post.shops;
  const caption = formatGuestPostBodyForDisplay(post.comment, post.hashtags);
  const name = post.author_display_name?.trim() || "ゲスト";
  const locationLabel = getPostCardLocationLabel(userLocation, shop);
  const when = formatRelativePostedAt(post.posted_at);
  const isRecentTonight = isWithinRecentPostsWindow(post.posted_at);

  async function sharePost() {
    const url =
      shop?.id && typeof window !== "undefined"
        ? `${window.location.origin}/shop/${shop.id}`
        : "";
    if (!url) return;
    try {
      if (navigator.share) {
        await navigator.share({ title: shop?.name ?? "mazare", url });
      } else {
        await navigator.clipboard.writeText(url);
      }
    } catch {
      /* cancelled */
    }
  }

  function openContactFlow() {
    if (!viewerCanContact) {
      onContactLoginRequired();
      return;
    }
    setContactOpen(true);
  }

  function handleMediaTap() {
    const now = Date.now();
    if (now - lastTapRef.current < 320 && contactAllowed && !contacted) {
      lastTapRef.current = 0;
      openContactFlow();
      return;
    }
    lastTapRef.current = now;
  }

  return (
    <article
      ref={viewRef}
      className="relative flex h-full w-full flex-col overflow-hidden bg-[#111118]"
      onClick={handleMediaTap}
    >
      <PostMediaCarousel post={post} isActive={isActive} />

      <div
        className="pointer-events-none absolute inset-0 bg-[radial-gradient(ellipse_at_center,transparent_40%,rgba(0,0,0,0.45)_100%)]"
        aria-hidden
      />

      <header className="relative z-10 shrink-0 px-4 pb-2 pt-[max(0.625rem,env(safe-area-inset-top))] pr-14">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <div className="flex max-w-[min(100%,14rem)] items-center gap-2">
              {post.author_profile_image ? (
                // eslint-disable-next-line @next/next/no-img-element
                <img
                  src={post.author_profile_image}
                  alt=""
                  className="h-8 w-8 shrink-0 rounded-full object-cover ring-2 ring-white/25"
                />
              ) : (
                <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-[#ff3d00] text-[11px] font-extrabold leading-none text-white ring-2 ring-white/25">
                  {authorInitial(post.author_display_name)}
                </span>
              )}
              {post.author_id ? (
                <Link
                  href={`/user/${post.author_id}`}
                  onClick={(e) => e.stopPropagation()}
                  className="pointer-events-auto min-w-0 truncate text-[13px] font-bold leading-none text-[#eeeaf4] [text-shadow:0_1px_6px_rgba(0,0,0,0.85)]"
                >
                  {name}
                </Link>
              ) : (
                <p className="min-w-0 truncate text-[13px] font-bold leading-none text-[#eeeaf4] [text-shadow:0_1px_6px_rgba(0,0,0,0.85)]">
                  {name}
                </p>
              )}
              {post.author_id ? (
                <SafetyActionMenu
                  targetUserId={post.author_id}
                  targetPostId={post.id}
                  userLabel={name}
                  className="pointer-events-auto shrink-0"
                />
              ) : null}
            </div>
            {when ? (
              <p className="mt-1 pl-10 text-[10px] font-medium leading-none text-white/55">
                {when}
              </p>
            ) : null}
          </div>
          {isRecentTonight ? (
            <span className="shrink-0 rounded-full border border-[#ff3d00]/40 bg-[#ff3d00]/15 px-2 py-0.5 text-[9px] font-extrabold uppercase tracking-wider text-[#ff3d00]">
              Tonight
            </span>
          ) : null}
        </div>
      </header>

      <div className="relative z-10 mt-auto">
        <div
          className="pointer-events-none absolute inset-x-0 bottom-0 top-0 min-h-[11rem] bg-gradient-to-t from-[#080810]/96 via-[#080810]/50 to-transparent"
          aria-hidden
        />
        <div className="relative flex items-end gap-2 px-4 pb-3 pt-8">
          <div className="pointer-events-auto min-w-0 flex-1 space-y-1.5">
            <PostMergeContextBlock
              authorName={name}
              mazaru={mazaruDisplay}
              social={authorSocial}
              partySize={post.party_size}
              showContactButton={contactAllowed}
              contacted={contacted}
              contactLoading={contactLoading}
              onContact={openContactFlow}
            />

            {shop && (
              <>
                <Link
                  href={`/shop/${shop.id}`}
                  onClick={(e) => e.stopPropagation()}
                  className="block text-lg font-black leading-tight text-[#eeeaf4]"
                >
                  {shop.name}
                </Link>
                {locationLabel !== "—" && (
                  <p className="flex items-center gap-1 text-[11px] text-[#9994a8]">
                    <FeedPinIcon />
                    {locationLabel}
                  </p>
                )}
              </>
            )}

            <ReelCaption text={caption} />
          </div>

          <div className="relative z-10 flex shrink-0 flex-col items-center gap-2 pb-0.5">
            {contactAllowed ? (
              <ActionButton
                label={contacted ? "連絡済み" : "連絡する"}
                caption={contacted ? "連絡済" : "連絡する"}
                count={contactCount > 0 ? contactCount : undefined}
                disabled={contactLoading || contacted}
                onClick={() => openContactFlow()}
              >
                <FeedContactIcon
                  size={22}
                  color={contacted ? "#00e87a" : "#ffffff"}
                  sent={contacted}
                />
              </ActionButton>
            ) : null}
            <ActionButton
              label="コメント"
              count={liveComments}
              onClick={() => setCommentsOpen(true)}
            >
              <FeedCommentIcon />
            </ActionButton>
            <ActionButton label="シェア" onClick={() => void sharePost()}>
              <FeedShareIcon />
            </ActionButton>
          </div>
        </div>
      </div>

      <VibePostCommentSheet
        vibePostId={post.id}
        open={commentsOpen}
        onClose={() => setCommentsOpen(false)}
        onCountChange={handleSheetCommentCount}
      />

      <ContactPostSheet
        open={contactOpen}
        onClose={() => setContactOpen(false)}
        shopName={shop?.name ?? "お店"}
        authorName={name}
        submitting={contactLoading}
        onSubmit={async (message) => {
          await onContact(message);
          setContactOpen(false);
        }}
      />
    </article>
  );
}