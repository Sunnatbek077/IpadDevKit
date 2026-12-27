# v0.53.1.8 experience log

- Real v0.53.1.7 ON-mode data: 70 navigation spans, 79.746 ms mean, 174.637 ms maximum; 37 above 100 ms. 28 search applies from 4 input events, 874 indexed dialogs. Maximum callback gap 1,918.977 ms.
- Confirmed source inefficiencies: unconditional repeated local search, count-only badges sorting full matching folders, unconditional badge invalidation on unchanged read events, all-visible-cell repaint on selection. Moved background query/filter/count preparation off-main and added revision guards; preserved existing shared filter logic.
- New instrumentation distinguishes navigation child spans, search worker/commit, folder worker/commit and conversation lifecycle. Same-peer expanded split-view root reuse only; distinct chat switching still needs attribution.
- Linux C regression tests passed; Mac Foundation and iOS 8 ARMv7s build/device verification pending. No claimed FPS improvement before real device results.
- Do not proceed to feature roadmap until device performance and regression checklist pass.
