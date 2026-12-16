export interface Migration {
  readonly version: number;
  readonly name: string;
  readonly upSql: string;
}

export const MIGRATIONS: readonly Migration[] = [
  {
    version: 1,
    name: 'initial_schema',
    upSql: `
      CREATE TABLE IF NOT EXISTS workspaces (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        path TEXT NOT NULL UNIQUE,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );

      CREATE TABLE IF NOT EXISTS sessions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        workspace_id TEXT REFERENCES workspaces(id) ON DELETE SET NULL,
        cwd TEXT NOT NULL,
        session_file TEXT NOT NULL UNIQUE,
        archived INTEGER NOT NULL DEFAULT 0,
        model_provider TEXT,
        model_id TEXT,
        thinking_level TEXT,
        parent_session_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );

      CREATE INDEX IF NOT EXISTS idx_sessions_workspace_id ON sessions(workspace_id);
      CREATE INDEX IF NOT EXISTS idx_sessions_archived ON sessions(archived);
      CREATE INDEX IF NOT EXISTS idx_sessions_updated_at ON sessions(updated_at DESC);

      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    `,
  },
  {
    version: 2,
    name: 'add_session_approval_policy',
    upSql: 'ALTER TABLE sessions ADD COLUMN approval_policy TEXT;',
  },
  {
    version: 3,
    name: 'add_assistants_and_session_binding',
    upSql: `
      CREATE TABLE IF NOT EXISTS assistants (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        icon TEXT NOT NULL DEFAULT 'bot',
        system_prompt TEXT NOT NULL DEFAULT '',
        model_provider TEXT,
        model_id TEXT,
        thinking_level TEXT,
        skill_ids_json TEXT NOT NULL DEFAULT '[]',
        is_builtin INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
      CREATE UNIQUE INDEX IF NOT EXISTS idx_assistants_name ON assistants(name);
      ALTER TABLE sessions ADD COLUMN assistant_id TEXT;
    `,
  },
  {
    version: 4,
    name: 'replace_disabled_approval_policy',
    upSql: `
      UPDATE app_settings SET value_json = '"always"'
        WHERE key = 'approval_policy' AND json_extract(value_json, '$') = 'disabled';
      UPDATE sessions SET approval_policy = 'always'
        WHERE approval_policy = 'disabled';
    `,
  },
  {
    version: 5,
    name: 'separate_session_model_overrides',
    upSql: `
      ALTER TABLE sessions ADD COLUMN model_override_provider TEXT;
      ALTER TABLE sessions ADD COLUMN model_override_id TEXT;
      ALTER TABLE sessions ADD COLUMN thinking_override TEXT;
      UPDATE sessions SET
        model_override_provider = model_provider,
        model_override_id = model_id,
        thinking_override = thinking_level;
    `,
  },
  {
    version: 6,
    name: 'distinguish_all_and_selected_skills',
    upSql: `
      UPDATE assistants SET skill_ids_json = 'null' WHERE skill_ids_json = '[]';
    `,
  },
  {
    version: 7,
    name: 'add_auto_approval_rules',
    upSql: `
      CREATE TABLE IF NOT EXISTS auto_approval_rules (
        id TEXT PRIMARY KEY,
        pattern TEXT NOT NULL UNIQUE,
        kind TEXT NOT NULL DEFAULT 'command_prefix',
        enabled INTEGER NOT NULL DEFAULT 1,
        builtin INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    `,
  },
  {
    version: 8,
    name: 'add_multi_agent_roles_and_pipelines',
    upSql: `
      ALTER TABLE assistants ADD COLUMN can_be_primary INTEGER NOT NULL DEFAULT 1;
      ALTER TABLE assistants ADD COLUMN can_be_delegated INTEGER NOT NULL DEFAULT 1;
      ALTER TABLE assistants ADD COLUMN allowed_tools_json TEXT;
      ALTER TABLE assistants ADD COLUMN mcp_servers_json TEXT;
      ALTER TABLE assistants ADD COLUMN max_concurrency INTEGER NOT NULL DEFAULT 3;
      ALTER TABLE assistants ADD COLUMN max_cost_usd REAL;
      ALTER TABLE assistants ADD COLUMN role_category TEXT NOT NULL DEFAULT 'general';

      CREATE TABLE IF NOT EXISTS agent_pipelines (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL DEFAULT '',
        steps_json TEXT NOT NULL,
        is_builtin INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    `,
  },
  {
    version: 9,
    name: 'add_workspace_source_metadata',
    upSql: `
      ALTER TABLE workspaces ADD COLUMN source_type TEXT NOT NULL DEFAULT 'local';
      ALTER TABLE workspaces ADD COLUMN git_url TEXT;
      ALTER TABLE workspaces ADD COLUMN git_branch TEXT;
      ALTER TABLE workspaces ADD COLUMN git_parent_path TEXT;
    `,
  },
];
