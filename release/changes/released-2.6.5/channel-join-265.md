For: everyone
Changelog: After you log in, Wuber finds drivers within seconds even when the game is slow to let it into its channel.
Player text: After you log in, Wuber finds drivers within seconds even when the game is slow to let it into its channel.
# Proof: Wuber/Net/Base.lua (startup discovery does not wait on a slow game channel join; tests/net/channel_join_265_test.lua)
Restart: no
