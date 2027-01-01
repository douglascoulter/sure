# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

A household running its own self-hosted Sure, checking its money on a phone as much as on a computer.

## Product Purpose

Sure is a personal finance app: accounts, transactions, budgets, cash flow and net worth in one place. It succeeds when the household can see where it stands and what needs attention without digging.

## Positioning

An open-source, self-hostable finance app, so the household's financial data stays on its own server. This copy is a fork of the community Sure project, itself a fork of the archived Maybe Finance.

## Operating Context

Frequent checks of net worth, budget status, spending by category and cash flow, plus chores such as categorizing transactions. An AI assistant panel sits alongside the app.

## Capabilities and Constraints

- Rails app with Hotwire and Stimulus, Tailwind v4, `DS::*` view components, and design tokens in `design/tokens/sure.tokens.json`.
- Light and dark themes, a privacy mode that hides figures, and classic and compact layouts for transaction lists.
- Localized: user-facing strings go through `t()`.
- New styles in the design system files need the owner's explicit permission.
- The fork still merges from upstream, so broad changes carry a merge cost.

## Brand Commitments

The name is Sure and it has its own logo. Standing visual preference: the familiar finance-app look (white cards, soft depth, one green accent), finished to the level of Monarch Money and Copilot Money. "Maybe" and its logo are trademarks and must not be used. The repository carries the AGPLv3 license.

## Evidence on Hand

Demo data generator (`app/models/demo/generator.rb`) and dashboard screenshots in `docs/screenshots/`.

## Product Principles

- Net worth and headline figures, budget status, where money went, and things needing action should each stand out clearly.
- The improvement must be plainly visible, not so subtle it still looks plain.
- Figures stay truthful and legible; color is never the only signal of a state.
