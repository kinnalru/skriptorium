#!/usr/bin/env ruby
# frozen_string_literal: true

require 'socket'
require 'uri'
require 'faraday'
require 'json'

CLIENT_ID     = ENV.fetch('GOOGLE_CLIENT_ID')
CLIENT_SECRET = ENV.fetch('GOOGLE_SECRET')
SCOPE         = 'https://www.googleapis.com/auth/blogger'
REDIRECT_URI  = 'http://localhost:8085'
AUTH_URL      = 'https://accounts.google.com/o/oauth2/v2/auth'
TOKEN_URL     = 'https://oauth2.googleapis.com/token'

# Step 1: Build authorization URL
# access_type=offline  -> request refresh token
# prompt=consent       -> force consent screen so refresh_token is always returned
auth_params = {
  'client_id' => CLIENT_ID,
  'redirect_uri' => REDIRECT_URI,
  'scope' => SCOPE,
  'response_type' => 'code',
  'access_type' => 'offline',
  'prompt' => 'consent'
}
auth_uri = "#{AUTH_URL}?#{URI.encode_www_form(auth_params)}"

puts <<~MSG

  ============================================================
  Open this URL in your browser and authorize:
    #{auth_uri}
  ============================================================

  Waiting for authorization on #{REDIRECT_URI}...
MSG

# Step 2: Start a tiny HTTP server to catch the redirect
server = TCPServer.new(8085)

client = server.accept
request = client.gets

puts request

# Parse authorization code from request line, e.g.:
# GET /?code=4/abc...&scope=... HTTP/1.1
match = request.match(/code=([^&\s]+)/)
puts match

code = match[1] if match

# Send a simple response back to the browser
client.print <<~HTTP
  HTTP/1.1 200 OK\r\n
  Content-Type: text/html; charset=utf-8\r\n
  Connection: close\r\n
  \r\n
  <h1>Authorization complete!</h1>
  <p>You can close this tab and return to the terminal.</p>
HTTP

client.close
server.close

unless code
  puts "\nError: no authorization code received."
  exit 1
end

puts 'Authorization code received. Exchanging for tokens...'

# Step 3: Exchange code for tokens
response = Faraday.post(TOKEN_URL, {
                          'grant_type' => 'authorization_code',
                          'code' => code,
                          'redirect_uri' => REDIRECT_URI,
                          'client_id' => CLIENT_ID,
                          'client_secret' => CLIENT_SECRET
                        })

unless response.success?
  puts "Token exchange failed: #{response.status} #{response.body}"
  exit 1
end

data = JSON.parse(response.body)

if data['error']
  puts "Error: #{data['error']} - #{data['error_description']}"
  exit 1
end

puts "\nSuccess!"
puts "access_token:  #{data['access_token']}"
puts "refresh_token: #{data['refresh_token']}" if data['refresh_token']
puts "expires_in:    #{data['expires_in']}"
puts "token_type:    #{data['token_type']}"
