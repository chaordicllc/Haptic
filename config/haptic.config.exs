# Haptic persistent configuration
# This file is managed by mix haptic.config.mode task
# Only the :default_mode and :sandbox_base_dir entries will be updated; other configuration entries are preserved

import Config

config :haptic, :default_mode, :babysit

config :haptic, :sandbox_rules, [file_patterns_to_include: ["*.ex", "*.exs"], file_patterns_to_skip: [], max_age_minutes: 60, max_changeset_size_mb: 10, max_commits_per_pr: 5, max_file_count: 50, tool_categories_requiring_pr: [:write, :delete, :modify]]