@tool
class_name BubbleLook
extends Resource
## How a bubble with words in it looks (BubbleBox draws it): a file you can edit in the Inspector, resources/ui/bubble_look.tres. The colours
## aren't here: each person has their own (the words and the edge, on the SpeechBubble in their scene).

@export var font: Font                                    ## the letters; empty = the game's own
@export_range(8, 40) var words_size := 16                 ## how big the words are
@export_range(6, 30) var small_size := 12                 ## how big the name over them is, and the key that goes on
@export_range(80.0, 700.0, 5.0) var most_width := 270.0   ## a longer line than this goes on in the next one. Less = narrower and taller bubbles
@export var padding := Vector2(12.0, 7.0)                 ## the room round the words: at the sides, above and below
@export_range(0.0, 40.0, 0.5) var corner := 9.0           ## how round its corners are; 0 = square
@export_range(0.0, 10.0, 0.25) var edge_width := 1.5      ## how thick the line round it is
@export_range(0.0, 1.0, 0.05) var solid := 0.86           ## how much of the world behind it is covered: 1 = all of it
@export_range(2.0, 60.0, 1.0) var tail_width := 13.0      ## how wide its tail starts
@export_range(0.0, 80.0, 1.0) var tail_length := 13.0     ## how far over a head it hangs: its tail fills that
@export_range(0.0, 400.0, 5.0) var tail_most := 150.0     ## a bubble that had to make room for another reaches back to its head this far at most
