"""The plain lights that no photograph was needed for, and the small ones that share a model. The named lighthouses are in `towers.py`.
SOURCE: the directory of lighthouses at ibiblio.org/lighthouse (pages miwl, minwl, miwu, wi, widp and va), read December 31, 2026."""
WHITE, RED, BLACK, BRICK, STONE, GRAY, GREEN, BROWN = '#d6d3c8', '#a5281f', '#24272a', '#93492f', '#8f8a7e', '#5a5c5e', '#2f7a55', '#6b3527'      # the Coast Pilot calls Thimble Shoal Light brown
# shape, height (1 is Big Sable Point), colors from the ground up, the lantern (none on a plain post), and the walls and roof of a dwelling beside it or a round base under it
LIGHTS = {
    'pentwater-north-light': dict(shape='pole', h=.42, wall=[WHITE, GREEN, WHITE], lantern=None),
    # Small lights that look alike share a picture. A board on a post is red and three-sided, or green and square
    'pole-red': dict(shape='pole', h=.34, wall=[WHITE, RED, WHITE], lantern=None),
    'pole-green': dict(shape='pole', h=.34, wall=[WHITE, GREEN, WHITE], lantern=None),
    'tower-red': dict(shape='round', h=.42, wall=[RED], lantern=RED),
    'post-red': dict(shape='post', h=.26, wall=[RED], lantern=None),
    'post-green': dict(shape='post', h=.26, wall=[GREEN], lantern=None),
    'marquette-breakwater-light': dict(shape='pole', h=.4, wall=[WHITE, RED, WHITE], lantern=None),
}
