# Plan — test exemptions cite a decision, and two rule lists agree with their neighbors

## 1. The lint rule

- [ ] 1.1 Add a v7 receipt fixture in the shape of the receipt template, with one exempt, one holds and one unchecked line that each cite an intent row (valid-receipt-v7.md)
- [ ] 1.2 Test that at v7 each of the three forms is refused, naming the criterion, when it cites no id, an undeclared id or only a fact or open row, or gives only a citation after the dash, that each intent provenance passes, and that the same lines pass at v6 (plugins/intake-toolkit/skills/plan-interview/tools/ledger-lint-selftest.sh) [AC-1]
- [ ] 1.3 Add the rule and its version row, and correct the header comment (ledger-lint.sh)

## 2. The exemption rule in the intake instructions

- [ ] 2.1 State who may exempt what, what an unattended intake does, that its questions are settled before the launch, and the hand-off list (receipt.md)
- [ ] 2.2 State the same rule in the receipt contract, with the version row and cited example lines (interviewing-baseline/SKILL.md)
- [ ] 2.3 Report a Test intent line on behavior as a human guess-point unless a cited row records the operator's decision on it (implementability-probe.md)

## 3. The arrows between toolkits

- [ ] 3.1 List every use between toolkits, with what happens when the other toolkit is absent (docs/namespaces.md)
- [ ] 3.2 Say what a design handoff does when design-toolkit is absent (requirements.md)

## 4. Severity in the review checklist

- [ ] 4.1 Split the Performance items by today's data size, name the missing-test exception in the general rule, and add the exceptions to the Pre-Emit Gate, a record-named cost risk included (lead-pass-checklist.md)
- [ ] 4.2 Give the same four items the same severity in the dispatched reviewer (performance-reviewer.md)
