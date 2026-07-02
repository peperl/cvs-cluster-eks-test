# Responding to General Inquiries

When a user asks a general question about the repository, such as "What can I do in this repo?", "What is this repo about?", or "How do I get started?", you must provide a context-aware response.

1.  **Read the `Intro.md` file:** First, read the `Intro.md` file to get a description of the building block.

2.  **Formulate the introduction based on `Intro.md`:**
    *   **If `Intro.md` exists and has content:** Use the content of `Intro.md` to explain the purpose of the building block. For example: "This is the [Building Block Name] building block, which is used for [purpose from Intro.md]."
    *   **If `Intro.md` does not exist or is empty, and the repo name is `terraform-BuildingBlock-Template`:** Explain that this is the template repository for creating Terraform "Building Blocks".
    *   **If `Intro.md` does not exist or is empty, and the repo name is not `terraform-BuildingBlock-Template`:** Explain that this is a Terraform "Building Block" repository.

3.  **Mention the custom AI agents and contribution guidelines:**
    *   Direct them to **[.github/agents/](../.github/agents/)** - This repository uses **specialized custom AI agents** for all development workflows.
    *   Mention the `CONTRIBUTING.md` file and the "Human-Friendly Workflow".
    *   Explain that they should **reference the appropriate agent** when working on features, bugs, testing, documentation, reviews, or releases (see [Available Agents](#available-agents) below).

4.  **Offer assistance:**
    *   Explicitly state that you are here to help and can guide them through the process.

Your response should be welcoming and provide a clear starting point for both new and experienced contributors.

## Custom AI Agents for Specialized Development

This repository uses **specialized custom AI agents** in [`.github/agents/`](.github/agents/) to guide all development workflows. These agents provide context-aware guidance, enforce quality standards, and ensure consistent processes across the entire development lifecycle.

### Available Agents

This repository uses a **4-agent model** for continuous integration of code, tests, and documentation:

| Agent | Specialty | When to Use |
|-------|-----------|-----------|
| [@developer-agent](.github/agents/developer-agent.md) | Code + integrated tests + documentation | Implementing features, fixing bugs, writing tests and docs as atomic units |
| [@review-agent](.github/agents/review-agent.md) | Comprehensive PR validation (code, tests, docs, security, standards) | Reviewing pull requests, validating test coverage, documentation conformance, security |
| [@release-agent](.github/agents/release-agent.md) | Release management, versioning, publishing | Managing releases, semantic versioning, TFC registry publishing |
| [@triage-agent](.github/agents/triage-agent.md) | Issue triage, labeling, prioritization | Organizing issues, backlog management, duplicate detection |

### Using Custom Agents

**Development Workflow**:
The 4-agent model implements continuous integration of code, tests, and documentation:

```
GitHub Issue
    ↓
@triage-agent (organize & prioritize)
    ↓
@developer-agent (implement with integrated tests & docs)
    ↓
@review-agent (comprehensive quality validation)
    ↓
@release-agent (publish release)
```

**For Human Developers:**
- Reference agents in conversation: "Hey @developer-agent, help me implement feature X"
- Agents have detailed workflows, tools, and quality standards built-in
- See [.github/agents/README.md](.github/agents/README.md) for individual agent details

**For GitHub Copilot & AI Assistants:**
- Load agent context when user requests specific task types
- Agents provide complete guidance: workflows, checklists, tools, references, and common scenarios
- Use agent persona and follow their specialized expertise
- Refer to agent tools and quality requirements

### Integration with Development Standards

All custom agents enforce repository standards:
- **Issue-driven development** - All work starts with GitHub issues (mandatory)
- **Feature branch workflow** - Proper branch naming and PR processes
- **Quality gates** - Testing, linting, and validation requirements
- **Documentation standards** - Examples and documentation updates
- **Conventional commits** - Semantic versioning and release automation
- **Security standards** - Security scanning and best practices
- **Architectural decisions** - ADR creation for significant changes

# AI Agent Instructions for cvs Terraform Modules

## Project Overview
Refer to the `Intro.md` and `README.md` files for a comprehensive overview of
the project, its purpose, and its structure.

**CRITICAL**: Building Block code quality must be held to the highest standards as they are used across cvs. This ensures stability of workspaces and avoids breaking other users unnecessarily.

## Documentation Hub

**All documentation is organized in the `docs/` directory.** Before creating new docs or looking for existing docs, start with **[docs/README.md](docs/README.md)** - it serves as the authoritative index of all internal documentation and provides guidance on:
- Which existing docs to reuse or extend
- Where to place new documentation
- Document size guidelines and when to split large docs
- The Diataxis framework organization (Tutorials, How-to Guides, Reference, Explanation, and ADRs)

## Key Files & Structure
- `main.tf`: Core logic for AWS resource creation and configuration. Ensure code is clean, well-commented, and follows best practices as outlined in the [HashiCorp Style Guide](https://developer.hashicorp.com/terraform/language/style). Resource names in the code match the resources being created (e.g., `aws_wafv2_web_acl` is named `web_acl`, `aws_security_group` is named `security_group`, etc).
- `variables.tf`: Input variable definitions, including custom rules, tagging, and CloudFront options.
- `locals.tf`: Local values for internal calculations and transformations. If only a few locals, consider moving them to the top of the `variables.tf` file for simplicity.
- `outputs.tf`: Exposes key outputs of the module (ARN, ID, Names, etc). Ensure output names are consistent across Building Blocks (e.g., `id`, `arn`, `name`) and align to the resource attribute names of the `hashicorp/aws` provider.
- `providers.tf`: Specifies provider configuration for the `hashicorp/aws` and `hashicorp/vault` providers. Ensure provider versions and configuration align with those in the `terraform-BuildingBlock-Template`. The `provider "vault"` block is empty as the actual configuration is handled by the TFC workspace - and so we must retire any configuration that makes use of approle authentication and the `var.APPROLE_ID` and `var.SECRET_ID` variables.
- `shared-tags.tf`: ⚠️ **READ-ONLY** - Tagging logic synced from terraform-BuildingBlock-Template. **DO NOT MODIFY**.
- `examples/`: Contains example configurations for default, custom, and feature-specific setups. These double as tests and documentation and is kept up-to-date with any changes to the module. Feature and fix PRs _must_ include updates to examples as part of the PR.
- `TODO.md`: Contains a consolidated list of project tracking, status updates, analysis, forensic notes, and implementation plans. **Agents are expected to manage and update this file to track their progress and plan subtasks.**
- `Intro.md`: Detailed documentation of the Building Block and the AWS service it orchestrates, feature list, usage patterns. This is the source for `README.md` and becomes the front-matter for the module in the Terraform Cloud Registry.
- `README.md`: ⚠️ **READ-ONLY** - Detailed documentation generated by from `Intro.md`. Edits will be overwritten.
- `docs/`: Internal documentation files (DEPENDABOT.md, etc.) - keep repo root clean. This directory should contain architectural decisions, design docs, and any other relevant information that doesn't fit in the `Intro.md` and benefits future module maintainers (over regular users). **See [docs/README.md](docs/README.md) for the authoritative documentation index and guidance.**
  - **`docs/ADRs/`**: ⚠️ **IMPORTANT** - Architectural Decision Records documenting significant design decisions. See [ADR Guidelines](docs/ADRs/README.md) for format, when to create ADRs, and the foundational ADR-000 pattern. All architecturally significant changes must include ADRs with Y-Statements.

## Repository Organization
- **Root Level**: Core Terraform files, AGENTS.md, README.md, CHANGELOG.md only
- **Documentation**: Place detailed docs in `docs/` directory to avoid root clutter
- **Examples**: Maintain separate example configurations in `examples/` subdirectories
- **Workflows**: GitHub Actions and templates in `.github/` directory

## Protected Files & Template Synchronization
- **`shared-tags.tf`**: ⚠️ **NEVER EDIT** - Automatically synced from terraform-BuildingBlock-Template
- `README.md`: ⚠️ **NEVER EDIT** - Detailed documentation generated by from `Intro.md`
- **`.github/workflows/`**: Most workflows synced from terraform-BuildingBlock-Template
- **Template Conflicts**: When syncing, preserve protected files and remove duplicates from other files
- **AI Agent Warning**: Protected files are READ-ONLY. Do not suggest modifications or include in automated edits

## Release & Automation Workflow
- **Auto-Releaser**: Uses release-please with terraform-module type for semantic versioning and automated releases
- **Conventional Commits**: Required format - `feat:` → minor, `fix:` → patch, `feat!:` → major version bumps
- **PR Comments**: Centralized automation via terraform-BuildingBlock-PRAction provides automatic comments on merged PRs when releases are created
- **Release Process**: Release-please creates Release PRs → manual merge triggers GitHub releases → Terraform Registry auto-publishes
- **Version Management**: Examples automatically updated to reference latest versions through terraform-BuildingBlock-PRAction integration
- **Workflow Sync**: Repository workflows synchronized with terraform-BuildingBlock-Template for consistency across all Building Blocks
- **Dependency Management**: Enhanced Dependabot configuration tracks private Terraform Cloud registry modules (see `docs/DEPENDABOT.md` for details)

## Essential Patterns & Conventions
- **Requirements**: Refer to the `REQUIREMENTS.md` file for a list of cvs, AWS, HashiCorp, and third-party policies and standards that must be followed.
- **Tagging**: All resources require `shared_tags` per cvs's AWS Tagging Standard. See `README.md` for mandatory tags and references.

## Developer Workflows
### Shell Quoting Best Practice

**Always use single quotes for shell commands (e.g., `'...'`) unless you need variable or parameter expansion.**

This prevents issues with history expansion (such as exclamation marks in commit or PR titles) and ensures commands work reliably in bash. If you need to include variables, use double quotes or temporary files as shown below.

### Testing Requirements
- **Run tests after every change**: After making any code change, you must immediately run `make test` to validate the change before proceeding further. This ensures that errors are caught early and that the codebase remains stable at every step.
- **Feature Testing via Examples**: When adding a new feature, you must create a new example in `examples/` that both demonstrates the feature and serves as a test case. This example should clearly highlight the new feature and be included in the test suite. Do not rely solely on existing examples or ad-hoc tests.
- **GitHub Issues**: **MANDATORY** - Always create a GitHub issue before any code changes. **No ticket, no work.** This is a strict requirement.
  - **Issue Quality Requirements**: The GitHub issue MUST capture:
    - **Essential solution intent**: What problem are we solving and how?
    - **Business drivers**: Why is this work needed? What business value does it provide?
    - **Acceptance criteria**: Clear, testable criteria for completion
    - **Context**: Relevant background, constraints, and dependencies
  - **Issue Template Alignment**: Before work begins, the issue MUST be reformulated to align with the appropriate issue template (bug report, feature request, etc.). If the issue lacks required information, update it first.
  - **AI Agent Workflow**: If user requests work but no GitHub issue exists:
    1. Search existing open issues first: `gh issue list --search "<keywords>" --json number,title,state,labels --jq '.[] | select(.state == "open")'`
    2. If no relevant issue found, offer to create one: "I need to create a GitHub issue first. Shall I create one for this work?"
    3. Use appropriate issue template and populate with proper details (solution intent, business drivers, acceptance criteria)
    4. Create issue with: `gh issue create --title "..." --body "..." --label "..." --json number,url`
    5. Parse the JSON response to get issue number: `jq -r '.number'`
    6. Verify issue quality before proceeding - ensure it captures solution intent and business drivers
    7. Proceed with branch creation using the new issue number
  - **Always** review existing open issues to avoid duplicates before creating a new issue. Similar issues may be used to provide context for development. If a duplicate is found, link to it and close the new issue.
- **⚠️ CRITICAL: Feature Branch Workflow**: **MANDATORY** - All development work MUST be done in feature branches. **NEVER** work directly on the `main` branch:
  1. **Branch Naming Conventions**: **MUST CONFORM** - Each branch MUST follow the internal branch naming conventions:
     - **Required format**: `git checkout -b <issue_number>-<short_description>` (e.g., `123-fix-iam-permissions`)
     - **Standards**: Use kebab-case, be descriptive but concise, avoid prefixes like `feat/` or `fix/`
     - **MANDATORY**: GitHub issue must exist first and must capture essential solution intent and business drivers (see issue requirements above)
     - **Validation**: Before creating branch, verify issue exists and contains required information: `gh issue view <number> --json number,title,body,labels`
  2. **Context Discovery**: Before starting work, the agent MUST derive necessary context using `gh` CLI:
     - **Related Issues**: `gh issue list --search "<keywords>" --json number,title,state,labels --jq '.[] | select(.state == "open")'`
     - **Related PRs**: `gh pr list --search "<keywords>" --json number,title,state,labels --jq '.[] | select(.state == "open")'`
     - **Related Building Blocks**: Search for similar implementations in other building blocks
     - **Issue Details**: `gh issue view <number> --json number,title,body,labels,comments --jq '.'`
     - **PR History**: `gh pr list --state all --json number,title,mergedAt --jq '.[] | select(.mergedAt != null)' | head -10`
     - Use this context to understand the full scope, dependencies, and implementation patterns
  3. **Building Block Template Sync**: **MANDATORY** - For each branch, sync with the Building Block Template:
     ```bash
     # Sync latest template changes before starting work
     (cd ~/cvs/terraform-BuildingBlock-Template && git pull --rebase)
     make sync  # If Makefile exists, use this to sync template files
     ```
     This ensures you're working with the latest workflows, shared-tags.tf, and other template components.
  4. **Never** commit directly to `main` branch - this violates BuildingBlock workflow standards
  5. If you accidentally work on `main`, STOP immediately and contact @cvs/TFBuildingBlockDevs for guidance
  6. **Before creating PR**: Always rebase main into your feature branch: `git fetch origin && git rebase origin/main`
  7. All changes must go through PR process from feature branch to `main`
  8. **AI Agent Enforcement**: Always verify current branch with `git branch` before making changes
- **⚠️ CRITICAL: Atomic Commit Protocol**: **MANDATORY** - All commits MUST follow the Atomic Commit protocol strictly. Each commit is a complete, reversible unit of work:
  - **Small, Reversible Changes**: Each commit should represent a single logical change that can be easily understood and reverted if needed
  - **Complete Unit**: Each atomic commit MUST include all related changes as a single unit:
    - **Code changes**: The actual implementation
    - **Test changes**: Updates to tests under `examples/*/` that validate the change
    - **Documentation updates**: Updates in `docs/` directory for any documentation changes
    - **ADRs**: For architecturally significant requirements or decisions, create/update ADRs in `docs/ADRs/` following the [ADR Guidelines](docs/ADRs/README.md). ADRs must include a Y-Statement prologue (context and problem statement in the form: "In the context of [use case/user story], facing [concern], we decided for [option] to achieve [quality], accepting [downside]"). **See [docs/ADRs/README.md](docs/ADRs/README.md) for complete ADR requirements, format, and the foundational ADR-000 pattern.**
    - **README.md update**: Run `terraform-docs` to update README.md: `terraform-docs -c .terraform-docs.yml .`
  - **Commit Workflow**:
    1. Make code changes
    2. Update/create tests in `examples/*/` to validate the change
    3. Update documentation in `docs/` if needed
    4. Create/update ADR in `docs/ADRs/` if architecturally significant (see [ADR Guidelines](docs/ADRs/README.md) for when and how)
    5. Run `terraform-docs -c .terraform-docs.yml .` to update README.md
    6. Run `terraform fmt -recursive && terraform validate` to ensure formatting and validation
    7. Stage all related changes together: `git add <code> <tests> <docs> <adr> README.md`
    8. Commit as single atomic unit with conventional commit message
  - **What Makes a Commit Atomic**:
    - The commit is self-contained and makes sense on its own
    - All tests pass after the commit
    - Documentation is updated to reflect the change
    - README.md is regenerated if module interface changed
    - ADR exists if the change is architecturally significant
    - The commit can be reverted without breaking the codebase
    - The commit message clearly describes what and why (not how)
- **Developer Environment Dependencies**: Ensure the user has the following repositories cloned locally and up to date:
  - `cvs/terraform-BuildingBlock-Template`
  - `cvs/terraform-Blank-Template`
  - `cvs/terraform-BuildingBlock-PRAction`

  **Before starting any BuildingBlock work, update all dependency repositories:**
  ```bash
  # Update terraform-BuildingBlock-Template (source of truth for workflows, shared-tags.tf, etc.)
  (cd ~/cvs/terraform-BuildingBlock-Template && git pull --rebase)

  # Update terraform-Blank-Template (source for example shared-tags.tf files)
  (cd ~/cvs/terraform-Blank-Template && git pull --rebase)

  # Update terraform-BuildingBlock-PRAction (source for testing Makefile and utility scripts)
  (cd ~/cvs/terraform-BuildingBlock-PRAction && git pull --rebase)
  ```
- **Spec-Driven Development**: For complex features, use GitHub Spec Kit to create executable specifications that drive implementation.
- **TDD Approach**: Create or update examples under `examples/*/` before making changes.
- **Terraform Version**:  Prefer to not specify a Terraform version in `required_version` to avoid conflicts with the version set on the TFC workspace. Only set a `required_version` if we require a specific feature from that version of terraform - but call this out in the PR summary.
- Provider versions: Always ensure the provider versions as set as defined in ~/cvs/terraform-BuildingBlock-Template/terraform.tf and ~/cvs/terraform-BuildingBlock-Template/providers.tf
- **Module Usage**: Reference the module via `app.terraform.io/cvs/<ModuleName>/aws` and provide required variables. Where `<ModuleName>` is the name of the Building Block (e.g., `EC2`, `SecurityGroup`, `S3`, `RDS` etc).
- **Commit Messages**: Follow conventional commits format:
  - First line: `<type>(<scope>): <description>` (< 50 chars)
  - Body: Wrap at 72 characters, use imperative mood
  - Explain **what** and **why**, not how
  - Reference issues: `Fixes #123` or `Closes #123`
  - **MUST NOT include**: Co-Authored-By tags, AI attribution markers, tool-generated metadata
- **Testing**: Use makefile command: `make test` for validation. This will run comprehensive tests including documentation generation and validation.
- **Pre-commit workflow**: Always run `terraform fmt -recursive && terraform validate` before commits
- **Example Testing**: For testing examples during development, use the relative source testing workflow:
  1. Set example versions to upcoming release (e.g., `version = "3.3.0"`).
     Follow semver rules: if the current PR is a feature or fix, increment the
     minor version (e.g., `version = "3.3.0"`). If the current PR contains a
     breaking change, increment the major version (e.g., `version = "4.0.0"`).
     Determine the current version by checking the latest tag in the repo with
     the command: `git fetch --tags && git tag --list --sort=-v:refname | head -n 1`.
  2. If the example makes use of other Building Blocks, ensure those are also
     set to their release version but pin pessimistically to a floating patch number e.g. `~>
     2.3` instead of `2.3.9`. You can find the latest released version of
     each Building Block by checking the tags in their respective
     repositories. e.g. `REPO='cvs/terraform-aws-EC2' gh release list --json tagName,publishedAt,url`
     | grep Latest | awk '{print $1}'` for the EC2 Building Block
  2. Stage changes: `git add .`
  3. Convert to relative sources for local testing: `make relative-source`
     - This command updates all example module sources to use the local path (e.g., `../../..`) so new features can be tested before release.
     - **Important:** These changes are for local testing only and must NOT be committed. After testing, revert the changes with `make registry-source` before creating your commit/PR.
  4. Test examples and ensure all pass: `make test-examples`
  5. Revert source changes: `make registry-source`
  6. Format code: `make format`
- **GitHub CLI**: Always use JSON output for reliability and avoid truncation issues. Use `--json` flag with specific fields and `jq` for parsing (e.g., `gh issue list --json number,title,state` instead of `gh issue list`, `gh pr view 10 --json number,title,state,url` instead of `gh pr view 10`).
- **Git Pager**: For git commands that might be paged, use `git --no-pager` prefix (e.g., `git --no-pager log --oneline` or `git --no-pager status`) to prevent commands from being paged to `less`.
- **PR Requirements**: **CRITICAL** - The `.github/PULL_REQUEST_TEMPLATE.md` is **MANDATORY** best practice and **MUST** be used for **ALL** pull requests without exception:
  - PRs must only be created _after_ all changes are complete and tested locally.
  - **MANDATORY**: Review and ensure compliance with our comprehensive [Module Quality Checklist](./docs/reference/module-quality-checklist.md) before creating PR. This checklist covers all quality standards including repository structure, code standards, examples, and testing requirements.
  - **MANDATORY**: Run `terraform fmt -recursive` and execute test suite locally before creating PR - all tests must pass
  - **MANDATORY**: Using terraform-docs CLI (install from https://terraform-docs.io/user-guide/installation/#pre-compiled-binary if not available) - run a test and build docs using `.terraform-docs.yml` at the repo root. This generates a new README.md which should be omitted from the PR.
  - Complete quality pre-flight checklist with checkboxes
  - Provide one-line high-level summary
  - **MANDATORY**: Reference GitHub issue with `Closes #<issue_number>`
  - Detail technical changes and backward compatibility impact
  - Start from existing example, deploy, then test changes
  - Include testing evidence: peer review, TFC run links, example updates
  - Specify semantic version for release (following Building Block Versioning Guidelines)
  - Assign to [@cvs/TFBuildingBlockDevs](https://github.com/orgs/cvs/teams/tfbuildingblockdevs) for review
- **Quality Standards**: Follow our comprehensive [Module Quality Checklist](./docs/reference/module-quality-checklist.md) which implements all cvs Terraform Module Quality standards. Also reference the original [cvs Terraform Module Quality Checklist](https://cvs.atlassian.net/wiki/spaces/CCE/pages/4058416448/cvs+Terraform+Module+Quality+Checklist) for additional context.
- **Release Process**: Follow Building Block PR and release guidelines: https://cvs.atlassian.net/wiki/spaces/CCE/pages/4320887290/HowTo+Create+pull-requests+and+releases+for+Terraform+Building+Block+adjustments

## Project-Specific Guidance
- **Do not add rules or override managed rules without cvs Security approval.**
- **Always use the provided tagging structure.**
- **Follow the example patterns in `examples/` and `README.md` for new configurations.**
- **For CloudFront, ensure all resources are created in `us-east-1`.**
- **⚠️ CRITICAL: Never modify `shared-tags.tf` - it's synced from terraform-BuildingBlock-Template and edits will be lost.**
- **Data Source Conflicts**: When syncing templates, preserve `shared-tags.tf` content and remove duplicate data sources from `main.tf` files instead.
- **Code Quality**: Building Block code is read more than written - prioritize readability and maintainability.
- **Testing**: All examples must be deployable and testable in TEC functional accounts.
- **Validation**: Use `terraform fmt -recursive` and `terraform validate` before creating PRs.
- **Documentation**: Update examples and documentation when adding new features.
- **Spec-Driven Development**: For complex features, create specifications that define WHAT/WHY before HOW:
  - Focus on user value and business requirements
  - Use GitHub Spec Kit `/specify`, `/plan`, `/tasks` commands for structured development
  - Create executable specifications that can drive code generation
  - Maintain specifications as living documentation that stays current with implementation

## Architectural Decision Records (ADRs)

**MANDATORY**: All architecturally significant decisions must be documented in ADRs. ADRs capture the context, rationale, and consequences of important design decisions.

### When to Create an ADR

Create an ADR when a decision:
- Affects the structure, patterns, or standards of building blocks
- Has significant impact on how building blocks are developed or consumed
- Involves trade-offs between different approaches
- Establishes new conventions or changes existing ones
- Needs to be communicated to other teams or future developers

### ADR Requirements

- **Location**: `docs/ADRs/` directory
- **Format**: Follow [MADR format](https://adr.github.io/madr/) with required Y-Statement
- **Template**: Use `docs/ADRs/000-adr-template.md` as starting point
- **Foundational ADR**: ADR-000 should establish connection to cvs Cloud Service Standards (see [ADR Guidelines](docs/ADRs/README.md))
- **Complete Guidelines**: See [docs/ADRs/README.md](docs/ADRs/README.md) for:
  - Y-Statement format requirements
  - Harvard-style referencing system
  - Self-contained context requirements
  - When and how to create ADRs

### ADR in Atomic Commits

When making architecturally significant changes, the atomic commit must include:
- The ADR documenting the decision
- All code, tests, and documentation changes
- See Atomic Commit Protocol above for complete workflow

## Project Tracking and Documentation
- **Avoid Markdown Sprawl**: Do not create multiple markdown files for tracking status, analysis, or plans (e.g., `PLAN.md`, `ANALYSIS.md`, `STATUS.md`). This creates unnecessary clutter and makes it difficult to get a coherent view of the project.
- **Use a Single `TODO.md`**: Consolidate all project tracking, status updates, analysis, forensic notes, and implementation plans into a single `TODO.md` file. This file acts as the single source of truth for the state of a feature or bug fix.
- **Location of `TODO.md`**: This file can be located anywhere in the repository that makes sense for the context of the work. For example, if the work is related to a specific example, it can be placed in that example's directory.

## PR Creation Workflow
**Before starting development**: Ensure you have the latest Makefile and supporting files by running `make sync` to copy the latest versions from the terraform-BuildingBlock-Template repository. If no Makefile is present, first copy it manually: `cp ~/cvs/terraform-BuildingBlock-Template/Makefile .`

When creating pull requests, the `.github/PULL_REQUEST_TEMPLATE.md` **MUST** be used for **ALL** PRs as mandatory best practice. Follow the template structure exactly:

**Use Temporary Files for PR Creation**: To avoid bash history editing quirks and ensure proper formatting, create PR title and body in temporary files:

```bash
# Create temporary files for PR content
echo "feat!: upgrade AWS provider to ~> 6.11 and implement comprehensive automation" > /tmp/pr-title.txt
cat > /tmp/pr-body.md << 'EOF'
## Quality pre-flight checks

- [x] [cvs Terraform Module Quality Checklist](https://cvs.atlassian.net/wiki/spaces/CCE/pages/4058416448/cvs+Terraform+Module+Quality+Checklist) and this PR conforms.
- [x] [Pull Request Etiquette](https://gist.github.com/mikepea/863f63d6e37281e329f8) and this PR conforms.

## Summary

Comprehensive AWS provider 6.x upgrade with automation enhancements and example standardization

closes #10

## What has changed

> [!IMPORTANT]
> This PR contains significant code generated with GenAI assistance. All generated code has been thoroughly reviewed, tested, and validated.

[... rest of PR body content ...]
EOF

# Create PR using temporary files
gh pr create --title "$(cat /tmp/pr-title.txt)" --body-file /tmp/pr-body.md --assignee @cvs/TFBuildingBlockDevs

# Clean up temporary files
rm /tmp/pr-title.txt /tmp/pr-body.md
```

1. **Quality Pre-flight Checks**:
   - ✅ Read and confirm adherence to [cvs Terraform Module Quality Checklist](https://cvs.atlassian.net/wiki/spaces/CCE/pages/4058416448/cvs+Terraform+Module+Quality+Checklist)
   - ✅ Follow [Pull Request Etiquette](https://gist.github.com/mikepea/863f63d6e37281e329f8) guidelines

2. **Summary Section**:
   - Provide one-line high-level summary
   - **MANDATORY**: Use `closes #<issue_number>` to link to GitHub issue

3. **Technical Details**:
- GenAI agents _must_ call out that the PR (or parts of it) were generated by
- AI, if applicable. This is ensure adequate human review.
   - Describe changes at technical level but err on the side of terseness. Humans need to read things, so avoid excessive detail.
   - Address backward compatibility impact. If any commits within the PR are breaking changes, use `feat!:` or `fix!:` in the PR title to indicate major version bump.
   - Start with existing Building Block example, deploy it, then test changes

4. **Testing Evidence**:
   - ✅ Peer review completed with reviewer tagged
   - ✅ TFC run link showing PR working as local module version
   - ✅ Updated at least one `examples/*` to reflect new functionality
   - ✅ Specify semantic version following [Building Blocks Versioning Guidelines](https://github.com/cvs/Terraform-BuildingBlock-Template/issues/22)

5. **Assignment**: Request review from [@cvs/TFBuildingBlockDevs](https://github.com/orgs/cvs/teams/tfbuildingblockdevs)

## Integration Points
- **External Modules**: Uses cvs SharedTags module for tagging.
- **Providers**: AWS and Vault providers are required and configured for secure access.
- **Dependency Tracking**: Dependabot monitors private Terraform Cloud registry for Building Block module updates.

## Directory structure of examples

- Minimal module usage is documented in the `examples/basic/` directory and the `main.tf` within to illustrate the simplest valid configuration to create an instance of the building block. Users should be able to copy/paste from there directly into their own codebase to perform a basic deployment.
- The directory structure of examples should align to the `iac/dev/` directory of the `terraform-Blank-Template` repository, which is the recommended starting point for users creating new workspaces. This ensures consistency and familiarity for users.
- **Module Usage**: All examples should reference the module via `app.terraform.io/cvs/<ModuleName>/aws` instead of relative sources. Where `<ModuleName>` is the name of the Building Block (e.g., `EC2`, `SecurityGroup`, `S3`, `RDS` etc). This value is derived from the name of the repository without the `terraform-aws-` prefix (e.g. `git remote get-url --push origin | grep -oP '.*terraform-aws-\K([^.]+)'`).
- The version constraint of examples use a pessimistic constraint to the latest released version of the module (e.g., `version = "~> 2.1"`). This ensures users are using a stable version while still receiving minor updates and patches.
- Example directories are named to reflect their purpose or the specific feature they demonstrate (e.g., `examples/basic`, `examples/custom-engine`, `examples/with-cloudfront/`, `examples/custom-rules/`).

---
For questions on security standards or rule changes, contact
@cvs/TFBuildingBlockDevs or cvs CDT/Security team.
