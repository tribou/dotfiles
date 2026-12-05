# covers: lib/repo.sh
# tests/mkrepo_command.bats
setup() {
  load 'test_helper/common_setup'
  common_setup
}

@test "mkrepo: prints usage and fails with no argument" {
  run bash -c "
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    mkrepo
  "
  [ "$status" -eq 1 ]
  assert_output --partial "Usage: mkrepo <project-name>"
}

@test "mkrepo: does not install skills and prints the add-agent-skills hint" {
  run bash -c "
    tmp=\$(mktemp -d)
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    gh() { echo \"gh \$*\"; }
    npx() { echo \"npx \$*\"; }
    mkrepo \"\$tmp/myrepo\" 2>&1
    [ ! -d \"\$tmp/myrepo/.claude/skills\" ] || echo 'SKILLS DIR CREATED'
  "
  assert_success
  refute_output --partial "npx"
  refute_output --partial "Add AI agent skills"
  refute_output --partial "SKILLS DIR CREATED"
  assert_output --partial "Created https://github.com/tribou/"
  assert_line --partial "add-agent-skills"
}

@test "mkrepo: creates .gitignore and stages it in the initial commit" {
  tmp="$(mktemp -d)"
  run bash -c "
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    gh() { echo \"gh \$*\"; }
    npx() { :; }
    mkrepo '$tmp/myrepo'
  "
  assert_success
  # staged alongside README in the initial commit
  assert_line --partial 'git add README.md .gitignore'
  assert_line --partial 'git commit -m Initial commit'
  # file exists with representative entries from each category
  local ignore="$tmp/myrepo/.gitignore"
  assert [ -f "$ignore" ]
  assert grep -qFx 'node_modules/' "$ignore"
  assert grep -qFx 'coverage/' "$ignore"
  assert grep -qFx 'mise.local.toml' "$ignore"
  assert grep -qFx '.env' "$ignore"
  assert grep -qFx '.env.local' "$ignore"
  assert grep -qFx '*.swp' "$ignore"
  assert grep -qFx '.DS_Store' "$ignore"
  assert grep -qFx '.opencode/local/' "$ignore"
  assert grep -qFx '.worktrees/' "$ignore"
}

@test "mkrepo: stops without claiming success when the initial commit fails" {
  run bash -c "
    tmp=\$(mktemp -d)
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; [ \"\$1\" != commit ]; }
    gh() { echo \"gh \$*\"; }
    npx() { echo \"npx \$*\"; }
    mkrepo \"\$tmp/myrepo\" 2>&1
  "
  assert_failure
  refute_output --partial "gh repo create"
  refute_output --partial "Created https://github.com"
}

@test "mkrepo: stops without claiming success when gh repo create fails" {
  run bash -c "
    tmp=\$(mktemp -d)
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    gh() { echo \"gh \$*\"; return 1; }
    npx() { echo \"npx \$*\"; }
    mkrepo \"\$tmp/myrepo\" 2>&1
  "
  assert_failure
  refute_output --partial "npx"
  refute_output --partial "Created https://github.com"
}

@test "add-agent-skills: installs all obra/superpowers and most tribou/dotfiles skills" {
  run bash -c "
    cd \"\$(mktemp -d)\"
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    npx() { echo \"npx \$*\"; }
    add-agent-skills 2>&1
    [ -d .claude/skills ] || echo 'NO SKILLS DIR'
  "
  assert_success
  assert_output --partial "npx --yes skills@latest add obra/superpowers"
  assert_output --partial "--agent opencode --agent claude-code -y"
  assert_output --partial "npx --yes skills@latest add tribou/dotfiles"
  assert_output --partial "--skill brainstorming-to-issue"
  assert_output --partial "--skill issue-to-plan"
  assert_output --partial "--skill organize-ai-context"
  assert_output --partial "--skill plan-to-implementation"
  assert_output --partial "--skill prd"
  assert_output --partial "--skill session-outline"
  refute_output --partial "blending-textured-backgrounds"
  refute_output --partial "NO SKILLS DIR"
}

@test "add-agent-skills: commits and pushes skills after successful install" {
  run bash -c "
    cd \"\$(mktemp -d)\"
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    npx() { echo \"npx \$*\"; }
    add-agent-skills 2>&1
  "
  assert_success
  assert_line --partial "git add -A"
  assert_line --partial "git commit -m Add AI agent skills"
  assert_line --partial "git push"
}

@test "add-agent-skills: warns and fails without committing when installation fails" {
  run bash -c "
    cd \"\$(mktemp -d)\"
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; }
    npx() { echo \"npx \$*\"; return 1; }
    add-agent-skills 2>&1
  "
  assert_failure
  assert_output --partial "Skill installation failed"
  refute_output --partial "git commit -m Add AI agent skills"
}

@test "add-agent-skills: fails when pushing the skills commit fails" {
  run bash -c "
    cd \"\$(mktemp -d)\"
    . '$REPO_ROOT/lib/_shared.sh'
    . '$REPO_ROOT/lib/repo.sh'
    git() { echo \"git \$*\"; [ \"\$1\" != push ]; }
    npx() { echo \"npx \$*\"; }
    add-agent-skills 2>&1
  "
  assert_failure
}
