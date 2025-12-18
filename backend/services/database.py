"""
MongoDB Database Connection Manager
Connects to Firestore MongoDB API
"""
import os
from pymongo import MongoClient
from pymongo.errors import ConnectionFailure, ServerSelectionTimeoutError
import traceback


class Database:
    """MongoDB database connection manager with circuit breaker pattern"""
    
    def __init__(self):
        self.client = None
        self.db = None
        self.db_name = None
        self.connect()
    
    def connect(self):
        """Establish MongoDB connection with proper configuration"""
        try:
            uri = os.environ.get('MONGODB_URI')
            self.db_name = os.environ.get('MONGODB_DB', 'cae-express-tra020')
            
            if not uri:
                raise ValueError("MONGODB_URI environment variable not set")
            
            print(f"🔗 Connecting to MongoDB: {self.db_name}...")
            
            # Connect with Firestore-compatible settings
            self.client = MongoClient(
                uri,
                maxPoolSize=50,
                minPoolSize=5,
                serverSelectionTimeoutMS=2000,
                socketTimeoutMS=1000,
                connectTimeoutMS=2000,
                retryWrites=False  # CRITICAL: Must be False for Firestore MongoDB API
            )
            
            # Test connection
            self.client.admin.command('ping')
            
            self.db = self.client[self.db_name]
            print(f"✅ Connected to MongoDB: {self.db_name}")
            
        except Exception as e:
            print(f"❌ MongoDB connection failed: {e}")
            traceback.print_exc()
            raise
    
    def get_leads_collection(self):
        """Get the leads collection"""
        if self.db is None:
            raise ConnectionError("Database not connected")
        return self.db['leads']
    
    def get_collection(self, name: str):
        """Get any collection by name"""
        if self.db is None:
            raise ConnectionError("Database not connected")
        return self.db[name]
    
    def test_connection(self):
        """Test if connection is alive"""
        try:
            self.client.admin.command('ping')
            return True
        except Exception as e:
            print(f"❌ Connection test failed: {e}")
            return False
    
    def close(self):
        """Close the database connection"""
        if self.client:
            self.client.close()
            print("🔌 MongoDB connection closed")
    
    def get_stats(self):
        """Get database statistics"""
        try:
            leads = self.get_leads_collection()
            return {
                "database": self.db_name,
                "total_leads": leads.count_documents({}),
                "connection_status": "connected" if self.test_connection() else "disconnected"
            }
        except Exception as e:
            return {
                "database": self.db_name,
                "error": str(e),
                "connection_status": "error"
            }


# Singleton instance
_db_instance = None


def get_database():
    """Get or create database singleton instance"""
    global _db_instance
    if _db_instance is None:
        _db_instance = Database()
    return _db_instance
