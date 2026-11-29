# Brand marks (offline build)

Use a brand mark only when a real product, provider, model family, channel, or
service identity helps the reader. Semantic `type` still explains what the node
does; `brand` explains whose product it is.

**Offline build:** only the bundled catalogue is available. This build does not
fetch brand pages, favicons or icons from the network, and `brands capture` is
disabled. Pinned `{ "url": ..., "sha256": ... }` brand objects from another
environment cannot be verified here and fail validation.

## Agent decision path

1. Search the built-in catalogue when the request names a recognizable brand:

   ```bash
   node bin/archify.mjs brands "Claude" --json
   ```

2. Put the returned canonical ID in the node, participant, or state:

   ```json
   {
     "id": "planner",
     "type": "backend",
     "label": "Claude",
     "brand": "claude"
   }
   ```

3. If there is no catalogue match, omit `brand`. Do not invent a URL or
   silently assign a visually similar company.

The catalogue ships as vector data inside the skill, so rendering and validation
stay fully offline.
