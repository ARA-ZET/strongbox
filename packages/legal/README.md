# packages/legal

The storage contract a client signs at pickup: a short list of key terms
summarised from [strongbox.co.za/terms](../../web/app/terms/page.tsx), plus
the sentence their signature accepts.

```
node packages/legal/build.mjs
```

writes

- `app/lib/core/constants/contract_terms.g.dart` — shown on the driver's and
  the client's sign screens (`ContractSummary`)
- `functions/src/contract-terms.g.json` — printed on the signed contract PDF
  (`functions/src/documents.js`)

When the website terms change in a way that matters at signing, update
`contract_terms.json`, bump `version` (the date), run the build and commit
the outputs. Each signed contract records the version it was signed under.
`app/test/core/contract_terms_test.dart` fails if an output is stale.
