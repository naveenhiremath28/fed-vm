CREATE TABLE IF NOT EXISTS  oidc_clients (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      client_id VARCHAR(255) NOT NULL UNIQUE,
      client_secret VARCHAR(255) NOT NULL,
      redirect_uris TEXT[] NOT NULL,
      post_logout_redirect_uris TEXT[] NOT NULL DEFAULT '{}',
      grant_types TEXT[] NOT NULL DEFAULT '{}',
      response_types TEXT[] NOT NULL DEFAULT '{}',
      scope VARCHAR(500) NOT NULL,
      token_endpoint_auth_method VARCHAR(100) NOT NULL,
      client_name VARCHAR(255),
      created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
  );
