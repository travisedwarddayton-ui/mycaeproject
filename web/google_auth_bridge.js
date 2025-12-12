/**
 * Google Auth Bridge - Pure JavaScript Implementation
 * 
 * This script provides a direct JavaScript interface for Google Sign-In
 * that bypasses Flutter's Firebase plugin platform channel.
 * 
 * Usage from Flutter:
 *   1. Call: window.googleAuthBridge.signIn()
 *   2. Returns: Promise with user data
 */

console.log('═══════════════════════════════════════════════════════════════');
console.log('🚀 LOADING: google_auth_bridge.js');
console.log('   Timestamp:', new Date().toISOString());
console.log('   User Agent:', navigator.userAgent);
console.log('   Is Mobile:', /iPhone|iPad|iPod|Android/i.test(navigator.userAgent));
console.log('═══════════════════════════════════════════════════════════════');

// Check if Firebase SDK is loaded
if (typeof firebase === 'undefined') {
  console.error('❌ CRITICAL: Firebase SDK not loaded yet!');
  console.error('   google_auth_bridge.js requires Firebase to be loaded first');
  console.error('   Check index.html - Firebase scripts should load before google_auth_bridge.js');
} else {
  console.log('✅ Firebase SDK detected (version:', firebase.SDK_VERSION || 'unknown', ')');
}

window.googleAuthBridge = {
  /**
   * Sign in with Google using Firebase POPUP (works on ALL browsers including privacy browsers)
   * Uses popup flow to avoid redirect persistence issues on Brave/DuckDuckGo
   * @param {string} stateData - Optional OAuth state parameter to preserve data during auth
   */
  signIn: function(stateData) {
    console.log('🌐 Google Auth Bridge: Starting POPUP-based sign-in...');
    console.log('   ✅ Using popup to work on privacy browsers (Brave, DuckDuckGo)');
    console.log('   ✅ Avoids redirect persistence issues');
    
    // 🔧 Save state data to localStorage (persists during popup)
    if (stateData) {
      try {
        const timestamp = Date.now();
        const uniqueKey = `cae_pending_auth_${timestamp}`;
        
        localStorage.setItem(uniqueKey, stateData);
        localStorage.setItem('cae_pending_auth_key', uniqueKey);
        localStorage.setItem('cae_pending_auth_timestamp', timestamp.toString());
        console.log('✅ State data saved to localStorage with key:', uniqueKey);
      } catch (e) {
        console.error('❌ Failed to save state:', e);
      }
    }
    
    return new Promise((resolve, reject) => {
      // Check if Firebase is loaded
      if (typeof firebase === 'undefined') {
        console.error('❌ Firebase not loaded');
        reject(new Error('Firebase SDK not loaded'));
        return;
      }
      
      try {
        // Create Google Auth Provider
        const provider = new firebase.auth.GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        
        console.log('🔍 Calling firebase.auth().signInWithRedirect()...');
        console.log('   This will redirect to Google sign-in page');
        console.log('   ✅ Opening popup for authentication');
        
        // Use POPUP (works on privacy browsers like Brave/DuckDuckGo)
        firebase.auth().signInWithPopup(provider)
          .then((result) => {
            console.log('✅ Popup sign-in successful!');
            console.log('   User:', result.user.email);
            
            // ✅ CRITICAL FIX: Extract OpenID Connect ID Token with full profile claims
            console.log('\n🔑 Extracting ID Token with OpenID Connect claims (POPUP flow)...');
            return result.user.getIdTokenResult()
              .then(idTokenResult => {
                console.log('✅ ID Token extracted successfully!');
                console.log('   Claims available:', Object.keys(idTokenResult.claims));
                
                // Extract OpenID Connect standard claims from token
                const claims = idTokenResult.claims;
                const google_profile = {
                  // OpenID Connect Standard Claims
                  sub: claims.sub || null,
                  email: claims.email || result.user.email || null,
                  email_verified: claims.email_verified || result.user.emailVerified || null,
                  name: claims.name || result.user.displayName || null,
                  given_name: claims.given_name || null,
                  family_name: claims.family_name || null,
                  picture: claims.picture || result.user.photoURL || null,
                  locale: claims.locale || null,
                  
                  // Firebase Auth Metadata
                  auth_time: claims.auth_time || null,
                  iss: claims.iss || null,
                  aud: claims.aud || null,
                  iat: claims.iat || null,
                  exp: claims.exp || null,
                  
                  // Additional Profile Fields
                  phone_number: result.user.phoneNumber || claims.phone_number || null,
                  phone_number_verified: claims.phone_number_verified || null,
                  
                  // Firebase-specific timestamps
                  creation_time: result.user.metadata?.creationTime || null,
                  last_sign_in_time: result.user.metadata?.lastSignInTime || null,
                  
                  // Optional profile fields
                  profile: claims.profile || null,
                  preferred_username: claims.preferred_username || null,
                  nickname: claims.nickname || null,
                  middle_name: claims.middle_name || null,
                  birthdate: claims.birthdate || null,
                  gender: claims.gender || null,
                  zoneinfo: claims.zoneinfo || null,
                  address: claims.address || null,
                  website: claims.website || null,
                  hd: claims.hd || null
                };
                
                console.log('✅ Google Profile extracted (POPUP flow):');
                console.log('   sub:', google_profile.sub);
                console.log('   given_name:', google_profile.given_name);
                console.log('   family_name:', google_profile.family_name);
                console.log('   email_verified:', google_profile.email_verified);
                console.log('   locale:', google_profile.locale);
                
                // Extract user data with google_profile included
                const userData = {
                  uid: result.user.uid,
                  email: result.user.email,
                  name: result.user.displayName,
                  photoUrl: result.user.photoURL,
                  idToken: null,
                  state: stateData || null,
                  google_profile: google_profile  // ← FIX: Include google_profile
                };
                
                // Get ID token for backend auth
                return result.user.getIdToken().then(idToken => {
                  userData.idToken = idToken;
                  console.log('✅ ID Token retrieved');
              
              // Create server session immediately
              return fetch('/api/auth/google/callback', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                  uid: userData.uid,
                  email: userData.email,
                  name: userData.name,
                  photo_url: userData.photoUrl,
                  id_token: userData.idToken,  // Backend expects snake_case!
                  state: userData.state
                })
              }).then(response => {
                if (!response.ok) {
                  console.error('❌ Server session creation failed:', response.status, response.statusText);
                  return response.text().then(text => {
                    console.error('   Response:', text);
                    throw new Error('Server returned ' + response.status);
                  });
                }
                return response.json();
              })
                .then(session => {
                  if (session.session_token) {
                    userData.sessionToken = session.session_token;
                    localStorage.setItem('cae_session_token', session.session_token);
                    console.log('✅ Server session created:', session.session_token.substring(0, 20) + '...');
                    
                    // Show success alert on mobile
                    if (/iPhone|iPad|iPod|Android/i.test(navigator.userAgent)) {
                      alert('✅ Authentication successful!\\n\\nEmail: ' + userData.email + '\\nToken: ' + userData.sessionToken.substring(0, 20) + '...');
                    }
                  } else {
                    console.warn('⚠️ No session token in response:', session);
                  }
                  
                  console.log('\n🔍 DIAGNOSTIC: POPUP userData before returning to Flutter:');
                  console.log('   userData keys:', Object.keys(userData));
                  console.log('   google_profile type:', typeof userData.google_profile);
                  console.log('   google_profile keys:', userData.google_profile ? Object.keys(userData.google_profile) : 'null');
                  console.log('   google_profile populated fields:', userData.google_profile ? Object.keys(userData.google_profile).filter(k => userData.google_profile[k] !== null).length : 0);
                  
                  resolve(userData);
                })
                .catch(err => {
                  console.warn('⚠️ Server session failed, returning user data anyway:', err);
                  
                  console.log('\n🔍 DIAGNOSTIC: POPUP userData before returning to Flutter (error path):');
                  console.log('   userData keys:', Object.keys(userData));
                  console.log('   google_profile type:', typeof userData.google_profile);
                  console.log('   google_profile keys:', userData.google_profile ? Object.keys(userData.google_profile) : 'null');
                  
                  resolve(userData);
                });
              });
              })
              .catch((tokenError) => {
                console.error('❌ POPUP: Failed to get ID token:', tokenError);
                console.warn('⚠️ POPUP: Falling back to basic user data without google_profile');
                
                // Fallback to basic userData with empty google_profile (prevents Flutter crash)
                const userData = {
                  uid: result.user.uid,
                  email: result.user.email || '',
                  name: result.user.displayName || 'Usuario Google',
                  photoUrl: result.user.photoURL || '',
                  idToken: null,
                  state: stateData || null,
                  google_profile: {}  // ← FIX: Empty map prevents TypeError in Flutter
                };
                
                console.log('\n🔍 DIAGNOSTIC: POPUP fallback userData:');
                console.log('   userData keys:', Object.keys(userData));
                console.log('   google_profile: {} (empty fallback)');
                
                resolve(userData);
              });
          })
          .catch((error) => {
            console.error('❌ Popup sign-in failed:', error);
            console.error('   Error code:', error.code);
            console.error('   Error message:', error.message);
            
            if (error.code === 'auth/popup-blocked') {
              alert('❌ Popup blocked!\\n\\nPlease allow popups for this site and try again.');
            }
            
            reject(error);
          });
        
      } catch (error) {
        console.error('❌ Bridge error:', error);
        reject(error);
      }
    });
  },
  
  /**
   * Get redirect result after user returns from Google sign-in
   * Call this on page load to check if user just signed in
   * 
   * MOBILE FIX: Wait for Firebase auth state to initialize before checking
   */
  getRedirectResult: function() {
    console.log('======================== REDIRECT RESULT CHECK START ========================');
    console.log('🔍 Checking for redirect result...');
    console.log('   Current URL:', window.location.href);
    console.log('   User Agent:', navigator.userAgent);
    console.log('   Is Mobile:', /iPhone|iPad|iPod|Android/i.test(navigator.userAgent));
    
    return new Promise((resolve, reject) => {
      if (typeof firebase === 'undefined') {
        console.error('❌ Firebase SDK not loaded');
        reject(new Error('Firebase SDK not loaded'));
        return;
      }
      
      console.log('\n⏳ MOBILE FIX: Waiting for Firebase auth state to initialize...');
      console.log('   This prevents checking before auth state is ready');
      console.log('   Timeout: 5 seconds max wait');
      
      let authStateResolved = false;
      
      // 🔧 CRITICAL MOBILE FIX: Wait for onAuthStateChanged before proceeding
      // On mobile, auth state takes longer to initialize after redirect
      const unsubscribe = firebase.auth().onAuthStateChanged((user) => {
        if (authStateResolved) return; // Already processed
        authStateResolved = true;
        
        console.log('\n🔔 Auth state changed event fired!');
        console.log('   User from auth state:', user ? user.email : 'null');
        
        // Unsubscribe immediately (we only need first event)
        unsubscribe();
        
        processAuthState();
      });
      
      // Timeout fallback: If auth state doesn't fire within 5 seconds, proceed anyway
      const timeoutId = setTimeout(() => {
        if (authStateResolved) return; // Already processed by auth state
        authStateResolved = true;
        
        console.warn('\n⚠️ Auth state timeout (5s) - proceeding without waiting');
        unsubscribe();
        processAuthState();
      }, 5000);
      
      function processAuthState() {
        clearTimeout(timeoutId);
        
        // Now check currentUser after auth state is ready
        console.log('\n👤 Checking firebase.auth().currentUser after auth ready:');
        const currentUser = firebase.auth().currentUser;
        if (currentUser) {
          console.log('✅ currentUser EXISTS!');
          console.log('   UID:', currentUser.uid);
          console.log('   Email:', currentUser.email);
          console.log('   DisplayName:', currentUser.displayName);
        } else {
          console.log('⚠️ currentUser is NULL (even after auth state ready)');
        }
        
        // Dump localStorage for debugging
        console.log('\n📦 localStorage COMPLETE DUMP:');
        for (let i = 0; i < localStorage.length; i++) {
          const key = localStorage.key(i);
          const value = localStorage.getItem(key);
          console.log(`   [${i}] ${key} = ${value ? value.substring(0, 100) : 'null'}...`);
        }
        
        console.log('\n🔍 Now calling firebase.auth().getRedirectResult()...');
        
        // Now proceed with getRedirectResult() after auth state is ready
        firebase.auth().getRedirectResult()
        .then(result => {
          console.log('\n📋 getRedirectResult() COMPLETE RESPONSE:');
          console.log('   result:', result);
          console.log('   result.user:', result.user);
          console.log('   result.credential:', result.credential);
          console.log('   result.operationType:', result.operationType);
          console.log('   result.additionalUserInfo:', result.additionalUserInfo);
          
          if (result.user) {
            const user = result.user;
            console.log('\n✅ ✅ ✅ REDIRECT SIGN-IN SUCCESSFUL! ✅ ✅ ✅');
            console.log('   User UID:', user.uid);
            console.log('   User email:', user.email);
            console.log('   User name:', user.displayName);
            console.log('   User photoURL:', user.photoURL);
            console.log('   User emailVerified:', user.emailVerified);
            console.log('   User phoneNumber:', user.phoneNumber);
            
            // CRITICAL: Retrieve OAuth state from sessionStorage OR localStorage
            // Firebase signInWithRedirect does NOT preserve custom state parameters!
            let oauthState = null;
            
            try {
              // Try sessionStorage first (fastest)
              oauthState = sessionStorage.getItem('oauth_state_backup');
              if (oauthState) {
                console.log('\n✅ ✅ OAuth state recovered from sessionStorage:');
                console.log('   Length:', oauthState.length, 'bytes');
                console.log('   Preview:', oauthState.substring(0, 50) + '...');
                sessionStorage.removeItem('oauth_state_backup');
              } else {
                console.warn('\n⚠️ sessionStorage EMPTY - trying localStorage backup...');
                
                // FALLBACK: Try localStorage (survives cross-origin redirects)
                const pendingKey = localStorage.getItem('cae_pending_auth_key');
                const timestamp = localStorage.getItem('cae_pending_auth_timestamp');
                
                if (pendingKey) {
                  console.log('   Found pending auth key:', pendingKey);
                  
                  oauthState = localStorage.getItem(pendingKey);
                  if (oauthState) {
                    console.log('\n✅ ✅ ✅ OAuth state RECOVERED from localStorage!');
                    console.log('   Length:', oauthState.length, 'bytes');
                    console.log('   Saved at:', new Date(parseInt(timestamp)).toISOString());
                    console.log('   Preview:', oauthState.substring(0, 50) + '...');
                    
                    // Clean up localStorage
                    localStorage.removeItem(pendingKey);
                    localStorage.removeItem('cae_pending_auth_key');
                    localStorage.removeItem('cae_pending_auth_timestamp');
                  } else {
                    console.error('❌ localStorage key found but data missing!');
                  }
                } else {
                  console.warn('❌ No pending auth data in localStorage either!');
                  console.warn('   User may have signed in without uploading PDF');
                }
              }
            } catch (e) {
              console.error('❌ Failed to retrieve OAuth state:', e);
            }
            
            // ✅ CRITICAL FIX: Extract OpenID Connect ID Token with full profile claims
            console.log('\n🔑 Extracting ID Token with OpenID Connect claims...');
            user.getIdTokenResult()
              .then(idTokenResult => {
                console.log('✅ ID Token extracted successfully!');
                console.log('   Claims available:', Object.keys(idTokenResult.claims));
                
                // Extract OpenID Connect standard claims from token
                const claims = idTokenResult.claims;
                const google_profile = {
                  // OpenID Connect Standard Claims
                  sub: claims.sub || null,
                  email: claims.email || user.email || null,
                  email_verified: claims.email_verified || user.emailVerified || null,
                  name: claims.name || user.displayName || null,
                  given_name: claims.given_name || null,
                  family_name: claims.family_name || null,
                  picture: claims.picture || user.photoURL || null,
                  locale: claims.locale || null,
                  
                  // Firebase Auth Metadata
                  auth_time: claims.auth_time || null,
                  iss: claims.iss || null,
                  aud: claims.aud || null,
                  iat: claims.iat || null,
                  exp: claims.exp || null,
                  
                  // Additional Profile Fields (if available)
                  phone_number: user.phoneNumber || claims.phone_number || null,
                  phone_number_verified: claims.phone_number_verified || null,
                  
                  // Firebase-specific timestamps
                  creation_time: user.metadata?.creationTime || null,
                  last_sign_in_time: user.metadata?.lastSignInTime || null,
                  
                  // Optional profile fields
                  profile: claims.profile || null,
                  preferred_username: claims.preferred_username || null,
                  nickname: claims.nickname || null,
                  middle_name: claims.middle_name || null,
                  birthdate: claims.birthdate || null,
                  gender: claims.gender || null,
                  zoneinfo: claims.zoneinfo || null,
                  address: claims.address || null,
                  website: claims.website || null,
                  hd: claims.hd || null  // Google Workspace domain
                };
                
                console.log('✅ Google Profile extracted:');
                console.log('   sub:', google_profile.sub);
                console.log('   given_name:', google_profile.given_name);
                console.log('   family_name:', google_profile.family_name);
                console.log('   email_verified:', google_profile.email_verified);
                console.log('   locale:', google_profile.locale);
                console.log('   auth_time:', google_profile.auth_time);
                
                const userData = {
                  uid: user.uid,
                  email: user.email || '',
                  name: user.displayName || 'Usuario Google',
                  photoUrl: user.photoURL || '',
                  state: oauthState,
                  google_profile: google_profile  // ← NEW: Complete profile data
                };
                
                console.log('\n✅ Returning COMPLETE user data to Flutter (with google_profile)');
                console.log('   google_profile fields populated:', Object.keys(google_profile).filter(k => google_profile[k] !== null).length);
                console.log('\n🔍 DIAGNOSTIC: userData structure before returning to Flutter:');
                console.log('   userData keys:', Object.keys(userData));
                console.log('   google_profile type:', typeof userData.google_profile);
                console.log('   google_profile keys:', userData.google_profile ? Object.keys(userData.google_profile) : 'null');
                console.log('   google_profile value:', JSON.stringify(userData.google_profile, null, 2).substring(0, 200));
                console.log('======================== REDIRECT RESULT CHECK END (SUCCESS) ========================\n');
                resolve(userData);
              })
              .catch(tokenError => {
                console.error('❌ Failed to get ID token:', tokenError);
                console.warn('⚠️ Falling back to basic user data without google_profile');
                
                // Fallback to basic userData with empty google_profile (prevents Flutter crash)
                const userData = {
                  uid: user.uid,
                  email: user.email || '',
                  name: user.displayName || 'Usuario Google',
                  photoUrl: user.photoURL || '',
                  state: oauthState,
                  google_profile: {}  // ← FIX: Empty map prevents TypeError in Flutter
                };
                
                console.log('\n⚠️ Returning basic user data (google_profile extraction failed)');
                console.log('   ✅ google_profile set to {} to prevent Flutter crash');
                console.log('======================== REDIRECT RESULT CHECK END (PARTIAL SUCCESS) ========================\n');
                resolve(userData);
              });
          } else {
            console.log('\nℹ️ No redirect result (result.user is null)');
            console.log('   Redirect data may have expired or been cleared');
            
            // CRITICAL FALLBACK: Check currentUser if redirect result is null
            console.log('\n🔄 FALLBACK: Checking currentUser since redirect result is null...');
            const currentUser = firebase.auth().currentUser;
            
            if (currentUser) {
              console.log('\n✅ ✅ ✅ FOUND CURRENT USER (FALLBACK)! ✅ ✅ ✅');
              console.log('   User UID:', currentUser.uid);
              console.log('   User email:', currentUser.email);
              console.log('   User name:', currentUser.displayName);
              
              // Try to get OAuth state for fallback case too
              let oauthState = null;
              try {
                const urlParams = new URLSearchParams(window.location.search);
                oauthState = urlParams.get('state');
                if (!oauthState) {
                  // Try sessionStorage
                  oauthState = sessionStorage.getItem('oauth_state_backup');
                  if (oauthState) {
                    sessionStorage.removeItem('oauth_state_backup');
                  } else {
                    // FALLBACK: Try localStorage
                    const pendingKey = localStorage.getItem('cae_pending_auth_key');
                    if (pendingKey) {
                      oauthState = localStorage.getItem(pendingKey);
                      if (oauthState) {
                        console.log('✅ FALLBACK: OAuth state recovered from localStorage');
                        localStorage.removeItem(pendingKey);
                        localStorage.removeItem('cae_pending_auth_key');
                        localStorage.removeItem('cae_pending_auth_timestamp');
                      }
                    }
                  }
                }
              } catch (e) {
                console.warn('⚠️ Failed to retrieve state in fallback:', e);
              }
              
              // ✅ CRITICAL FIX: Extract ID Token for fallback case too
              console.log('\n🔑 FALLBACK: Extracting ID Token with OpenID Connect claims...');
              currentUser.getIdTokenResult()
                .then(idTokenResult => {
                  console.log('✅ FALLBACK: ID Token extracted successfully!');
                  
                  const claims = idTokenResult.claims;
                  const google_profile = {
                    sub: claims.sub || null,
                    email: claims.email || currentUser.email || null,
                    email_verified: claims.email_verified || currentUser.emailVerified || null,
                    name: claims.name || currentUser.displayName || null,
                    given_name: claims.given_name || null,
                    family_name: claims.family_name || null,
                    picture: claims.picture || currentUser.photoURL || null,
                    locale: claims.locale || null,
                    auth_time: claims.auth_time || null,
                    iss: claims.iss || null,
                    aud: claims.aud || null,
                    iat: claims.iat || null,
                    exp: claims.exp || null,
                    phone_number: currentUser.phoneNumber || claims.phone_number || null,
                    phone_number_verified: claims.phone_number_verified || null,
                    creation_time: currentUser.metadata?.creationTime || null,
                    last_sign_in_time: currentUser.metadata?.lastSignInTime || null,
                    profile: claims.profile || null,
                    preferred_username: claims.preferred_username || null,
                    nickname: claims.nickname || null,
                    middle_name: claims.middle_name || null,
                    birthdate: claims.birthdate || null,
                    gender: claims.gender || null,
                    zoneinfo: claims.zoneinfo || null,
                    address: claims.address || null,
                    website: claims.website || null,
                    hd: claims.hd || null
                  };
                  
                  console.log('✅ FALLBACK: Google Profile extracted');
                  
                  const userData = {
                    uid: currentUser.uid,
                    email: currentUser.email || '',
                    name: currentUser.displayName || 'Usuario Google',
                    photoUrl: currentUser.photoURL || '',
                    state: oauthState,
                    google_profile: google_profile
                  };
                  
                  console.log('\n✅ FALLBACK: Returning COMPLETE currentUser data (with google_profile)');
                  console.log('\n🔍 DIAGNOSTIC: userData structure before returning to Flutter:');
                  console.log('   userData keys:', Object.keys(userData));
                  console.log('   google_profile type:', typeof userData.google_profile);
                  console.log('   google_profile keys:', userData.google_profile ? Object.keys(userData.google_profile) : 'null');
                  console.log('   google_profile value:', JSON.stringify(userData.google_profile, null, 2).substring(0, 200));
                  console.log('======================== REDIRECT RESULT CHECK END (FALLBACK SUCCESS) ========================\n');
                  resolve(userData);
                })
                .catch(tokenError => {
                  console.error('❌ FALLBACK: Failed to get ID token:', tokenError);
                  
                  const userData = {
                    uid: currentUser.uid,
                    email: currentUser.email || '',
                    name: currentUser.displayName || 'Usuario Google',
                    photoUrl: currentUser.photoURL || '',
                    state: oauthState,
                    google_profile: {}  // ← FIX: Empty map prevents TypeError in Flutter
                  };
                  
                  console.log('\n⚠️ FALLBACK: Returning basic currentUser data (no google_profile)');
                  console.log('   ✅ google_profile set to {} to prevent Flutter crash');
                  console.log('======================== REDIRECT RESULT CHECK END (FALLBACK PARTIAL) ========================\n');
                  resolve(userData);
                });
            } else {
              console.log('\n⚠️ currentUser is ALSO null - user truly not signed in');
              console.log('======================== REDIRECT RESULT CHECK END (NO USER) ========================\n');
              resolve(null);
            }
          }
        })
          .catch(error => {
            console.error('\n❌ ❌ ❌ REDIRECT RESULT ERROR! ❌ ❌ ❌');
            console.error('   Error:', error);
            console.error('   Error code:', error.code);
            console.error('   Error message:', error.message);
            console.error('   Error stack:', error.stack);
            console.log('======================== REDIRECT RESULT CHECK END (ERROR) ========================\n');
            reject(error);
          });
      }  // Close processAuthState function
    });
  },
  
  /**
   * Check if Google Auth is available
   * Enhanced with detailed logging for debugging
   */
  isAvailable: function() {
    const firebaseExists = typeof firebase !== 'undefined';
    const authExists = firebaseExists && typeof firebase.auth !== 'undefined';
    
    if (!firebaseExists) {
      console.error('❌ isAvailable() check FAILED: Firebase SDK not loaded');
      console.error('   typeof firebase:', typeof firebase);
      console.error('   Make sure Firebase scripts load before google_auth_bridge.js');
      return false;
    }
    
    if (!authExists) {
      console.error('❌ isAvailable() check FAILED: firebase.auth not available');
      console.error('   Firebase SDK loaded but auth module missing');
      console.error('   Make sure firebase-auth-compat.js is loaded');
      return false;
    }
    
    return true;
  },
  
  /**
   * Get current signed-in user (if any)
   */
  getCurrentUser: function() {
    if (!this.isAvailable()) return null;
    
    const user = firebase.auth().currentUser;
    if (!user) return null;
    
    return {
      uid: user.uid,
      email: user.email || '',
      name: user.displayName || 'Usuario Google',
      photoUrl: user.photoURL || ''
    };
  },
  
  /**
   * Clean up old pending auth data (older than 5 minutes)
   * Prevents localStorage pollution from abandoned sign-ins
   */
  cleanupOldPendingAuth: function() {
    try {
      const timestamp = localStorage.getItem('cae_pending_auth_timestamp');
      if (timestamp) {
        const age = Date.now() - parseInt(timestamp);
        const maxAge = 5 * 60 * 1000; // 5 minutes
        
        if (age > maxAge) {
          console.log('🧹 Cleaning up old pending auth data (age:', Math.floor(age / 1000), 'seconds)');
          const pendingKey = localStorage.getItem('cae_pending_auth_key');
          if (pendingKey) {
            localStorage.removeItem(pendingKey);
          }
          localStorage.removeItem('cae_pending_auth_key');
          localStorage.removeItem('cae_pending_auth_timestamp');
        }
      }
    } catch (e) {
      console.warn('⚠️ Failed to cleanup old pending auth:', e);
    }
  }
};

console.log('✅ Google Auth Bridge loaded and ready');

// Clean up old pending auth data on page load
window.googleAuthBridge.cleanupOldPendingAuth();
