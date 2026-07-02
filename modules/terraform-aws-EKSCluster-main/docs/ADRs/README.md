# Architectural Decision Records (ADRs)

This directory contains Architectural Decision Records for the EKSCluster Building Block. ADRs document significant design decisions, their rationale, and consequences.

## What is an ADR?

An Architectural Decision Record is a lightweight document that captures:
- **The decision** being made
- **Why** that decision was made
- **What alternatives** were considered
- **What consequences** result from the decision

ADRs help future maintainers understand the reasoning behind the architecture.

## ADRs in This Building Block

| ADR | Title | Date | Status |
|-----|-------|------|--------|
| [ADR-001](ADR-001-kube-proxy-conflict-resolution.md) | EKS Addon Conflict Resolution for kube-proxy | 2026-03-03 | ✅ Accepted |

## When to Create an ADR

Create an ADR when a decision:
- Affects the structure or behavior of the Building Block
- Has significant impact on how clusters are managed
- Involves trade-offs between different approaches
- Establishes new conventions or changes existing ones

**Examples**:
- Adding/removing a managed EKS addon
- Changing how authentication mode is configured
- Adopting new AWS features that impact cluster management

## ADR Format

All ADRs follow the MADR (Markdown Architecture Decision Records) format with a required Y-Statement prologue.

### Required Sections

1. **Y-Statement**: Context + Problem + Decision + Goal + Tradeoff
2. **Context and Problem Statement**: What triggered this decision?
3. **Decision**: What did we decide and why?
4. **Rationale**: Why this approach over alternatives?
5. **Alternatives Considered**: What else did we evaluate?
6. **Consequences**: What are the positive and negative effects?
7. **References**: Links to related issues, PRs, documentation

### Example Y-Statement

> In the context of **[situation]**, facing **[concern/problem]**, we decided for **[decision]**, to achieve **[benefit]**, accepting **[tradeoff]**.

Example from ADR-001:
> In the context of **upgrading EKS clusters that have pre-existing kube-proxy resources**, facing **conflicts when migrating from self-managed to EKS-managed kube-proxy addons**, we decided for **enabling conflict resolution in the EKS addon configuration with OVERWRITE strategy**, to achieve **uninterrupted cluster upgrades with Terraform as single source of truth**, accepting **potential reconfiguration of existing kube-proxy resources during addon adoption**.

## Using ADRs

### For Developers

When implementing a feature:
1. Check existing ADRs to understand prior decisions
2. If your work is architecturally significant, create an ADR
3. Reference ADR number in your commit message and PR
4. Include ADR in atomic commit alongside code changes

### For Users

Users wanting to understand design decisions:
1. Search ADRs by topic
2. Read Y-Statement for quick context
3. Read full ADR for detailed rationale
4. Check references for related issues and code

## References

- **[Markdown Architecture Decision Records](https://adr.github.io/madr/)** - ADR format specification
- **[Building Block Template ADRs](https://github.com/cvs/terraform-BuildingBlock-Template/tree/main/docs/ADRs)** - Examples from other Building Blocks
- **[DORA: Architectural Practices](https://dora.dev/)** - Research on architectural decision making

## Contributing ADRs

When contributing an ADR:

1. **Create file**: `ADR-NNN-title-in-kebab-case.md`
2. **Use template**: Follow MADR format with Y-Statement
3. **Include all sections**: Status, decision, rationale, alternatives, consequences
4. **Reference PR**: Link to GitHub issue/PR where decision was made
5. **Get review**: Submit for review by @cvs/TFBuildingBlockDevs

## ADR Status Values

- **Proposed**: Suggested but not yet decided
- **Accepted**: Decision made and implemented
- **Deprecated**: No longer applies (keep for historical reference)
- **Superseded**: Replaced by newer ADR (link new ADR)

---

**Last Updated**: 2026-03-03
