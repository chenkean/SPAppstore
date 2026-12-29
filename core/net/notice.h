/* notice.h - how the service has the unit show a notification, shared by both programs.
 *
 * The unit takes a notification from an app's view only as far as anybody has seen it work, and the view is there
 * whenever there is something to tell: without it the service has no network (permit.h). So the service writes one at a
 * time into a small block of shared memory, and the view (view/notices.cpp) hands it to the unit. */
#pragma once

#define NOTICE_MAP L"SPAppstoreNotice"
#define NOTICE_LONGEST 3u                   /* 0 short, 1 medium, 2 long, 3 extra long: the unit's names. It has a 4, too, of which nobody knows how long it is */
#define NOTICE_TAGS 40u                     /* a tag is one thing that is told about: a new notification of it takes the place of the last */

typedef struct {
  unsigned beat;                            /* view: GetTickCount() at its last look, never 0; 0: no view that knows this */
  unsigned want;                            /* service: counts up with each one, written last */
  unsigned tag;
  unsigned show;                            /* 1: show it, 0: take it away */
  unsigned duration;                        /* 0 to NOTICE_LONGEST */
  char title[96], text[240], picture[160];  /* UTF-8; picture: the path of a PNG */
  unsigned done;                            /* view: the last one it has dealt with, written last */
  unsigned taken;                           /* view: 1 when the unit was given it, 0 when this unit has no call for that */
} notice_block;
