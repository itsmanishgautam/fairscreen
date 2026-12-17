from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="FAIRSCREEN_", env_file=".env")

    data_uri: str = "data"          # local folder by default; S3 when set
    aws_profile: str = "fairscreen"
    aws_region: str = "us-east-2"


settings = Settings()