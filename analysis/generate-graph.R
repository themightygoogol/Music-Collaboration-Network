library(igraph)


NODES_FILEPATH <- "data/graph/artists.csv"
EDGES_FILEPATH <- "data/graph/collaborations.csv"


nodes <- read.csv(NODES_FILEPATH, stringsAsFactors = FALSE)
edges <- read.csv(EDGES_FILEPATH, stringsAsFactors = FALSE)

graph <- graph_from_data_frame(
  d = edges,
  directed = FALSE,
  vertices = nodes
)

plot(
    graph,
    vertex.size = 3,
    vertex.color = "steelblue",
    vertex.frame.color = NA,
    vertex.label.cex = 0.6,
    vertex.label.dist = 0.5,
    vertex.label.color = "black",
    edge.width = 0.5,
    edge.color = "grey70"
)
