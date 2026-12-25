@tool
class_name BubbleLook
extends Resource
## How everything you read from people looks, drawn as in a comic: a file you can edit in the Inspector, resources/ui/bubble_look.tres. What they say
## (BubbleBox) is paper with black ink; what you can do (AnswerBox, and the E: InteractPrompt) is black ink with pale letters. The paper's colour is
## each person's own: on the SpeechBubble in their scene. The letters: tools/comic/letters.js.

@export_group("Letters")
@export var font: Font                                    ## the letters
@export var loud: Font                                    ## the words written in CAPITALS, names and keys
@export_range(8, 40) var words_size := 16                 ## how big the words are
@export_range(6, 30) var small_size := 13                 ## how big a name is, and the key that goes on

@export_group("Bubble")
@export_range(80.0, 700.0, 5.0) var most_width := 250.0   ## a longer line than this goes on in the next one. Less = narrower and taller bubbles
@export var padding := Vector2(15.0, 9.0)                 ## the room round the words: at the sides, above and below
@export var ink := Color(0.02, 0.016, 0.024)              ## the black of the lines and the words
@export_range(0.0, 8.0, 0.1) var line_thin := 1.6         ## how thick the black line is where the light falls on it
@export_range(0.0, 12.0, 0.1) var line_thick := 3.6       ## how thick it is on the other side, down on the right
@export_range(0.0, 10.0, 0.1) var shade := 3.4            ## how wide the darker edge of the paper is; 0 = none
@export_range(0.0, 20.0, 0.5) var spikes := 9.0           ## how far the spikes of a yell stick out. A line is a yell when half of it is in CAPITALS

@export_group("Tail")
@export_range(2.0, 60.0, 1.0) var tail_width := 17.0      ## how wide the tail starts
@export_range(0.0, 80.0, 1.0) var tail_length := 20.0     ## how far over a head it hangs: its tail fills that
@export_range(0.0, 400.0, 5.0) var tail_most := 150.0     ## a bubble that had to make room for another reaches back to its head this far at most

@export_group("What you can do")
@export var pale := Color(1.0, 0.93, 0.8)                 ## the letters on black, and the keys
@export var picked := Color(1.0, 0.8, 0.25)               ## the answer E says
