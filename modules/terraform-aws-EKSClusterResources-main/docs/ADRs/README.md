# Architectural Decision Records (ADRs)

This directory contains Architectural Decision Records documenting significant architectural and design decisions for the cvs EKS Building Blocks.

## What is an ADR?

An Architectural Decision Record (ADR) captures an important architectural decision made along with its context and consequences. ADRs provide:

- **Historical Context**: Why decisions were made
- **Traceability**: Who made decisions and when
- **Knowledge Transfer**: New team members understand the "why" behind architecture
- **Change Management**: Clear record for future architectural changes

## ADR Format

Each ADR follows this structure:

1. **Title**: Short, descriptive name (e.g., "ADR-000: Alignment with cvs EKS Standard")
2. **Status**: Accepted, Proposed, Deprecated, or Superseded
3. **Date**: When the decision was made
4. **Context**: The issue or situation motivating the decision
5. **Decision**: The architectural decision and implementation approach
6. **Consequences**: Positive and negative impacts of the decision
7. **References**: Links to related documentation

## ADR Index

| ADR | Title | Status | Date |
|-----|-------|--------|------|
| [ADR-000](./ADR-000-alignment-with-cvs-eks-standard.md) | Alignment with cvs EKS Standard | Accepted | 2024-12-10 |

## ADR Lifecycle

```
   ┌─────────┐
   │Proposed │
   └────┬────┘
        │
        ▼
   ┌─────────┐
   │Accepted │◄─────┐
   └────┬────┘      │
        │           │
        ├─────┐     │
        │     │     │
        ▼     ▼     │
   ┌─────────┐  ┌────────────┐
   │Superseded│  │Deprecated  │
   └─────────┘  └────────────┘
```

- **Proposed**: Under review and discussion
- **Accepted**: Decision is approved and implemented
- **Deprecated**: Decision is no longer recommended but still in use
- **Superseded**: Replaced by a newer ADR (reference the new ADR number)

## Creating a New ADR

### When to Create an ADR

Create an ADR when you're making a decision that:

- Affects the structure or behavior of the system significantly
- Has long-term implications or is difficult to reverse
- Requires consensus among multiple stakeholders
- Future developers will need to understand the rationale

### ADR Numbering

ADRs are numbered sequentially:
- ADR-000: Genesis ADR (alignment with standards)
- ADR-001, ADR-002, etc.: Subsequent decisions in chronological order

### Template

```markdown
# ADR-XXX: [Title]

## Status

[Proposed | Accepted | Deprecated | Superseded by ADR-YYY]

## Date

YYYY-MM-DD

## Context

[Describe the issue or situation that requires a decision. Include:
- What problem are we solving?
- What constraints exist?
- What alternatives were considered?]

## Decision

[Describe the decision and how it will be implemented. Be specific about:
- What approach was chosen
- How it will be implemented
- Key technical details]

## Consequences

### Positive

[List the positive outcomes and benefits]

### Negative

[List the negative outcomes, trade-offs, and technical debt]

### Mitigation Strategies

[Describe how negative consequences will be mitigated]

## References

[Link to related documentation, RFCs, standards, etc.]

## Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | YYYY-MM-DD | Name | Initial version |
```

## Example Topics for Future ADRs

Potential architectural decisions that may warrant ADRs:

- **ADR-001**: Choice of Bottlerocket AMI vs Amazon Linux 2 for EKS nodes
- **ADR-002**: Decision to use Helm vs raw manifests for cluster components
- **ADR-003**: IRSA over EC2 instance profiles for pod AWS access
- **ADR-004**: Centralized logging architecture (Splunk integration)
- **ADR-005**: Blue-green deployment strategy for cluster upgrades
- **ADR-006**: Dedicated EKS subnets (100.64.64.0/18) for pod networking
- **ADR-007**: Two-workspace Terraform architecture (control vs data plane)
- **ADR-008**: Use of external-dns for automatic Route53 management
- **ADR-009**: ALB Ingress Controller vs NGINX Ingress Controller

## Related Documentation

- [cvs EKS Standard](../reference/cvs-eks-standard.md) - Official standard documented in ADR-000
- [Explanation Documents](../explanation/) - Conceptual background for architectural patterns
- [Reference Documentation](../reference/) - Technical specifications implementing these decisions

## Superseded ADRs

When an ADR is superseded, it is moved to an archive but kept for historical reference:

```
ADRs/
├── README.md
├── ADR-000-alignment-with-cvs-eks-standard.md
├── ADR-001-example-decision.md
└── archive/
    └── ADR-002-superseded-decision.md  ← Superseded ADRs here
```

## Review Process

Major architectural decisions should be reviewed by:

- **AIDE Architecture**: For alignment with cvs platform standards
- **AIDE Engineering**: For technical feasibility and implementation approach
- **C&DT (Cyber & Data Technology)**: For security implications
- **Product Teams**: For operational impact and usability

## Questions?

For questions about ADRs or to propose a new architectural decision:

- **Mode 1 Teams**: Contact CSE via [Cloud Requests](http://cvs.info/CloudRequests)
- **Mode 2 Teams**: Email AIDE Architecture team
- **General Inquiries**: Reference [cvs EKS User Guide](https://cvs.atlassian.net/wiki/spaces/AIDEDOC/pages/5810487639/cvs+EKS+User+Guide)
