import sys
from passlib.context import CryptContext
from sqlalchemy import create_engine, text

# Add current path to sys.path so we can import app
sys.path.append('.')

from app.db.base import Base
import app.models  # This populates the Base.metadata registry with all models

# Password hashing setup
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

def get_password_hash(password: str) -> str:
    return pwd_context.hash(password)

def main():
    database_url = "sqlite:///./cuddlebook.db"
    engine = create_engine(database_url)
    
    # Initialize the database schema
    print("Initializing database tables...")
    Base.metadata.create_all(bind=engine)
    
    email = "demo@cuddlebook.local"
    password = "Password123"
    name = "Demo User"
    
    hashed_pwd = get_password_hash(password)
    
    with engine.connect() as conn:
        try:
            res = conn.execute(text("SELECT id FROM users WHERE email = :email"), {"email": email}).fetchone()
            if res:
                print(f"User {email} already exists.")
                return
                
            conn.execute(
                text("INSERT INTO users (name, email, password_hash, created_at) VALUES (:name, :email, :password_hash, datetime('now'))"),
                {"name": name, "email": email, "password_hash": hashed_pwd}
            )
            conn.commit()
            print(f"Demo user created successfully!\nEmail: {email}\nPassword: {password}")
        except Exception as e:
            print(f"Error seeding demo user: {e}")

if __name__ == "__main__":
    main()
