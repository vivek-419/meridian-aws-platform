import os
from functools import lru_cache

from sqlalchemy import URL, create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker


class Base(DeclarativeBase):
    pass


def get_database_url() -> str | URL:
    url = os.getenv("DATABASE_URL")
    if url:
        return url
    return URL.create(
        drivername="postgresql+psycopg",
        username=os.getenv("DB_USER", "meridian"),
        password=os.getenv("DB_PASSWORD", "meridian"),
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "5432")),
        database=os.getenv("DB_NAME", "meridian"),
    )


@lru_cache(maxsize=1)
def get_engine():
    url = get_database_url()
    connect_args = {"check_same_thread": False} if isinstance(url, str) and url.startswith("sqlite") else {}
    return create_engine(url, pool_pre_ping=True, connect_args=connect_args)


def get_session_local():
    return sessionmaker(autocommit=False, autoflush=False, bind=get_engine())


def get_db():
    db = get_session_local()()
    try:
        yield db
    finally:
        db.close()
