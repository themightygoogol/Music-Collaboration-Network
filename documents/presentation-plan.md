# Introduction and Motivation

We are analysing collaboration between the top 100 streamed artists of all time on Spotify. This topic is interesting because it is often debated who the most influential artist of all time. While that cannot be completely analysed here, we can observe who the most prolific collaborators are and how they bring artists together.

• Clearly state the objectives or research questions guiding your project.

• Explain what makes your project novel, interesting, or different from existing work.

# Dataset and Graph Description

We used the MusicBrainz public database to get a record of all artists and songs throughout time. Analysing every single record would take far too long to compute, so we used Kworb to get a list of the top streamed artists according to Spotify (whose public API did not disclose this information). We could then filter the MusicBrainz song database to get only the songs made by the world's top artists. That way, graph analysis would be much more efficient. MusicBrainz offers its data in a PostgreSQL database dump. We scraped the top artists from html on kworb.net.

We modelled artists as nodes and single songs that both artists are credited in as edges in an undirected, unweighted graph. There can be duplicate edges if artists have collaborated multiple times.

We chose undirected because...
We chose unweighted because...

• Discuss any data cleaning, preprocessing, or assumptions made when constructing
the network.

# Methodology and Graph Analysis

• Explain the network science concepts, measures, and algorithms used in your
analysis.
• Justify your choice of methods and explain how they help address your research
questions.
• Briefly describe how you conducted your analysis, including the tools or
programming languages used.
• Include relevant network visualizations to illustrate the structure of your network.

# Results and Findings

• Present the main results of your network analysis using appropriate graphs, tables,
and visualizations.
• Explain what the results mean in the context of your project.
• Identify interesting patterns, relationships, or unexpected findings.
• Where appropriate, compare the results obtained using different network measures
or algorithms.
Simply presenting numerical results or graphs is not sufficient. You must explain what
your findings reveal about the network.

# Discussion and Critical Insights

• Discuss how your findings relate to network science concepts covered in class.
• Explain whether your findings address your original research questions.
• Highlight any interesting or unexpected observations and provide possible
explanations.
• Discuss limitations of your analysis and how they might affect your conclusions.
• Demonstrate critical thinking by interpreting your results rather than simply
describing them.

# Conclusion

• Summarize the main findings and contributions of your project.
• Highlight the most important takeaway from your analysis.
• Briefly discuss possible future work or improvements.

# Team Contributions

- Christopher: data pipeline, analysis of node degrees.
- Forest:
- Geoffrey:

• Clearly identify each team member's contributions to the project.
