# Settings shared by all scripts. Every path is relative to the repository root,
# so run the scripts from there. Each script has its own extra constants at the top.


DATA_DIR="data"
RAW_DATA_DIR="$DATA_DIR/raw"
TEMP_DATA_DIR="$DATA_DIR/temporary"
GRAPH_DATA_DIR="$DATA_DIR/graph"

TOP_ARTISTS_FILE="$GRAPH_DATA_DIR/artists.csv"
DB_DUMP_FILE="$RAW_DATA_DIR/mbdump.tar.bz2"
TABLES_DIRECTORY="$TEMP_DATA_DIR/mbdump"
TOP_ARTISTS_SONGS_FILE="$TEMP_DATA_DIR/top-artists-songs.csv"
EDGES_FILE="$GRAPH_DATA_DIR/collaborations.csv"
REQUIRED_TABLES=(artist artist_credit_name recording)
