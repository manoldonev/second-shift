# A flat discount off the cart total

An order can carry a `discount`, a flat amount taken off the cart total before it is charged.

## Acceptance criteria

- AC-1: `charge` takes the order's discount off the total.
- AC-2: A charge is never below zero.
