extends Node

var Players = {}

# Game round
enum State {OTHER_TURN, YOUR_TURN, WAIT_TURN}
var state: State

enum Phase {STANDOFF, BATTLE, DAMAGE} 
var current_phase: Phase    

var round_turn: int = 0
var start_hand_amount : int = 15
