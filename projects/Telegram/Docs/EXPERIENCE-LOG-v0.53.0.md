# v0.53.0 engineering notes
- Exact v0.52.9.2 reconstructed source, existing installer manifest extended for TGOrganization.m and organization-wire-test.
- Reuse native macOS host SDK for portable tests and classic ld64 for iOS target; keep legacy SSH options, scoped deployment, deploy-only verification and remote backup.
- Never conflate archive folder_id with custom dialogFilter IDs. Keep folder results separate from live dialog state and cache. Saved history is not ordinary peer history; keep it read-only until proper message/media routing exists.
- Verify real TLSchema.json on device, live server results, folder precedence, pagination and account boundaries. No global uicache or respring. PIE restoration remains unverified.
