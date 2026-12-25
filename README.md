# Dayshift

![Working the collections queue in Salesforce](docs/media/demo.webp)

**When people fall behind on a loan, somebody has to phone them. This is the screen that team works from in the morning: who's behind, worst first, and what each of them promised to pay.** It's a Salesforce app. The list comes from [nightshift](https://github.com/Michaelhoang8/nightshift), the overnight bank run that works out who is late.

Every late loan sits on a **120-day ruler**. It runs from the day a payment
was missed to the day the loan is written off, and the marker warms from
teal to crimson as the loan slides along. Collectors filter by how late a
loan is or by product. They log a member's promise to pay without leaving
the queue, and they open the loan for its full history.

| | |
|---|---|
| ![The collections desk](docs/media/desk.png) | ![Logging a promise to pay](docs/media/promise-form.png) |

## Who do you call first?

![A 1970s telephone. Twelve people who are behind on their card, five calls to make, and then who missed the next payment](docs/media/who-first.webp)

**Try it:** download [`docs/who-first.html`](docs/who-first.html) and open it. It's one file and works offline.

The app gives every loan a score and puts the highest first. Is that a good order? I checked it on 5,127 real people who were behind on a credit card, where we know who missed the next payment. With a thousand calls to make:

| Order the list by | People reached who missed the next payment | Share of the money they owed |
|---|---:|---:|
| **The app's score** | **695** | 49% |
| Longest behind first | 675 | 23% |
| Months behind × bill | 645 | **59%** |
| Biggest bill first | 583 | 58% |
| Luck | about 579 | |

So the score does what it was made for. It reaches the most people who won't pay, and twice the money you'd get by calling whoever's been behind the longest. A team that only cared about the money should multiply instead. What this can't show is who a phone call would have *helped*, because nobody recorded who got one.

The people are from [a bank in Taiwan in 2005](https://doi.org/10.24432/C55S3H) (I-Cheng Yeh, CC BY 4.0). Their sex, age, schooling and marriage are in the original and were left out. The sums are in [`calls/`](calls).

## How it fits together

1. **Every night**, nightshift's last step (`LNXTRT`) writes a CSV of every
   loan that is late, in a hardship arrangement or written off.
2. **The extract is posted** to `POST /services/apexrest/nightshift/extract`
   (`ExtractResource`).
   - Members and loans are upserted by their core-system keys, so sending
     the same file twice changes nothing.
   - A loan that drops off the list has caught up, so it is marked **cured**.
   - Bad rows are set aside and the rest still loads.
   - A file with the wrong header is refused whole, the way the batch
     refuses a bad file.
3. **A trigger** keeps each loan's queue priority current. Priority is a
   0–100 score from days late, amount past due and product. The trigger
   marks a promise **kept** when a payment covers it in time, and raises a
   task when a loan slides into 60 or 90 days late.
4. **Every morning at 7:00** a scheduled batch (`PromiseReviewBatch`) marks
   promises whose date has passed as **broken**, and gives the loan's owner
   a follow-up task.
5. **A Flow** gives a promise logged without a date a pay-by date a week
   out.
6. **The collections desk** is a Lightning Web Component on its own app
   page. It reads the queue through `CollectionsDeskController`, in user
   mode, so field and object security apply.

![A loan record with its escalation task](docs/media/loan-record.png)

## In a real org

This runs in a Salesforce Developer Edition org. The data came from
nightshift's November run: all 30 nightly extracts, posted in order through
the REST endpoint (`scripts/send_extract.py`).

The Apex tests run in the org. A sample run:

```
Outcome   Passed
Tests     20 passing, 0 failing
Coverage  97%  (ExtractImportService 98%, CollectionsDeskController 91%, everything else 100%)
```

The component's Jest tests run anywhere:

```
$ npm test
Tests:       8 passed, 8 total
```

`node --test calls/calls.test.mjs` checks the scoring page (5 tests), and CI also plays it in a browser at computer and phone size.

| | |
|---|---|
| `force-app/main/default/objects/` | `Loan__c`, `Promise__c` (master-detail to the loan), and a member number on Account |
| `force-app/main/default/classes/` | Extract import and REST resource, trigger handler, priority score, morning batch, desk controller, and the tests |
| `force-app/main/default/lwc/collectionsDesk/` | The desk, with its Jest tests |
| `force-app/main/default/flows/` | The default pay-by date |
| `force-app/main/default/permissionsets/` | **Dayshift Collector**: reads loans and logs promises; loan figures are read-only. **Dayshift Extract Feed**: for the integration user that posts the extract. |
| `calls/` | Who do you call first: the people, the four orders and their tests |
| `scripts/` | Posting extracts, seeding demo promises, scheduling the batch |

## Set it up in your own org

```
sf org login web --alias dayshift
sf project deploy start --source-dir force-app --target-org dayshift --test-level RunLocalTests
sf org assign permset --name Dayshift_Collector --target-org dayshift
python scripts/send_extract.py dayshift --every 4 path/to/nightshift/datasets/CU.LOAN.CRM.EXTRACT.G00*
sf apex run --file scripts/apex/seed_promises.apex --target-org dayshift
sf apex run --file scripts/apex/schedule.apex --target-org dayshift
```

## Honest scope

- The members, loans and promises in the app are fictional. Only the people in “Who do you call first?” are real.
- The loans come from nightshift's generated month. The promises to pay were
  seeded by `scripts/apex/seed_promises.apex`, standing in for a team's
  first week on the desk. The broken ones were then marked by the real
  morning batch.
- A Developer Edition org holds 5 MB of data, so it was given every fourth
  loan (`--every 4`): about 430 of the 1,800 late loans.
- The extract is posted by a script from a laptop. A bank would send it
  from the batch through an integration user with the Extract Feed
  permission set.
- CI runs the Jest tests. The Apex tests need an org, so they were run
  against the developer org, not in CI.
- It isn't a full collections system. It has no
  dialler, letters, regulatory contact limits or hardship workflow.
