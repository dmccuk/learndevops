# Writing a unit

A unit has two sides: its page on the site (sections 1 to 4) and its lab (section 5).

## 1. Add or update the unit in curriculum.yaml

Every unit is one line in `src/data/curriculum.yaml`:

```yaml
- { id: K2, track: K, stage: deploy, runsIn: codespaces, minutes: 45, prerequisites: [K1, C2], title: "Deploying an app", outcome: "Run the course app as a Deployment and reach it through a Service", status: planned }
```

The build checks every field. See spec section 7.1 for what each one means.

## 2. Create or sync the page

```sh
npm run sync
```

This creates `src/content/docs/units/<id>.mdx` as a stub if it is missing, and keeps the page's title and description in step with the YAML.

## 3. Write the page

Replace the `<UnitStub />` component with the full unit template (spec section 7.3), in this order:

1. Header: `<UnitHeader id="K2" />`
2. You'll be able to: the outcome plus two to four specific bullet points
3. Before you start: prerequisites in plain words, each linked to its unit
4. Where this fits: `<WhereThisFits id="K2">` with your paragraph inside
5. Start the lab: the environment to open, then `./start <id>`
6. The lesson: 400 to 1,200 words, why before how
7. The lab: numbered steps, each command in its own block with expected output underneath
8. Check your work: `./check <id>` with sample PASS output
9. Common errors: at least three, each as "What you see", "Why", "Fix"
10. Clean up: `./cleanup <id>`; for AWS units, a step to confirm nothing is left running
11. Video (optional): `<VideoEmbed />`
12. What's next: `<WhatsNext id="K2" />`
13. Set `lastChecked` in the front matter

Follow the [style guide](style-guide.md).

## 4. Change the status

Set `status: draft` while you work. Draft units are built but left out of the sitemap. Set `status: published` when the unit and its lab pass review.

## 5. Build the lab

Copy `labs/_template/` to `labs/<id>/`, with the unit ID in lower case, and edit each file:

| File | Needed | What it does |
| --- | --- | --- |
| `lab.yaml` | Yes | The unit ID, where it runs, the tools it needs and the servers it starts |
| `starter/` | No | Files copied into the learner's workspace, `~/workspace/<id>/` |
| `start.sh` | No | Builds the rest of the starting state. Must be safe to run twice |
| `check.sh` | Yes | One `check` line per criterion. Prints PASS or FAIL for each |
| `cleanup.sh` | No | Removes anything created outside the workspace and the lab servers |
| `solution/` | Yes | The finished files, plus `solve.sh` for the commands a learner would type |

The scripts are sourced by the lab commands, so they need no shebang and no setup. They can use these helpers:

- `check "What must be true" "What to try if it isn't" command [args...]`
- `on <server> '<command>'` runs a command on a fleet server as the learner.
- `on_root <server> '<command>'` runs it as root.

Rules for a good check script:

- Check the result, not the method. Test that nginx answers on port 80, not that the learner typed a certain command.
- Write each hint as the next thing to try, in one line.
- The starter files must fail at least one line, and the solution must pass them all.

Units that need several servers set `runsIn: fleet` and list them, for example `fleet: [control, web1, web2]`. See [labs/_fleet/README.md](../labs/_fleet/README.md).

Test the lab from start to cleanup:

```sh
bin/ld-lab test <id>
```

This starts the lab, confirms the starter files fail `./check`, applies the solution, confirms it passes, starts again to prove your work is kept, and cleans up. The `Labs` workflow runs the same test on every pull request, for every lab that runs on the fleet or in Codespaces.

## Future option

TODO(owner): a browser terminal embedded in the page, using the open-source v86 emulator, could replace the link to webvm.io for browser units (spec section 9.2). Not in scope yet.
